/* bootanim.c v2 - bootanimation.zip en framebuffer, sobre tty7
 * Uso: bootanim [zip] [archivo_fin] [segundos]
 *   zip          /etc/bootanimation.zip
 *   archivo_fin  /tmp/boot_done  (si existe: corta de inmediato)
 *   segundos     4  (tras ese tiempo termina la pasada en curso y sale)
 * Compilar: gcc -O2 -static -DSTBI_NO_LINEAR -DSTBI_NO_HDR bootanim.c -o bootanim
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <fcntl.h>
#include <unistd.h>
#include <time.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <linux/fb.h>
#include <linux/kd.h>
#include <linux/vt.h>
#define STB_IMAGE_IMPLEMENTATION
#define STBI_ONLY_PNG
#include "stb_image.h"

typedef struct { char name[128]; unsigned char *data; uint32_t size; } Ent;
typedef struct { int count, pause; char dir[64]; } Part;

static Ent ents[4096]; static int nents;
static Part parts[64]; static int nparts;
static int FPS = 30;
static const char *doneflag = "/tmp/boot_done";
static unsigned char *fb; static struct fb_var_screeninfo vi; static struct fb_fix_screeninfo fi;

static int cmp(const void *a, const void *b){ return strcmp(((Ent*)a)->name, ((Ent*)b)->name); }
static int done(void){ return access(doneflag, F_OK) == 0; }
static double now(void){ struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
static void nap_ms(long ms){ struct timespec t = { ms/1000, (ms%1000)*1000000L }; nanosleep(&t, NULL); }

static void load_zip(const char *path){
    FILE *f = fopen(path, "rb"); if(!f){ perror(path); exit(1); }
    fseek(f, 0, SEEK_END); long n = ftell(f); rewind(f);
    unsigned char *z = malloc(n); if(fread(z, 1, n, f) != (size_t)n) exit(1); fclose(f);
    long o = 0;
    while(o + 30 <= n && *(uint32_t*)(z+o) == 0x04034b50){
        uint16_t method = *(uint16_t*)(z+o+8), nl = *(uint16_t*)(z+o+26), el = *(uint16_t*)(z+o+28);
        uint32_t cs = *(uint32_t*)(z+o+18);
        if(method != 0){ fprintf(stderr, "zip comprimido: usa zip -0\n"); exit(1); }
        Ent *e = &ents[nents++]; if(nl > 127) nl = 127;
        memcpy(e->name, z+o+30, nl); e->name[nl] = 0;
        e->data = z+o+30+nl+el; e->size = cs;
        o += 30 + nl + el + cs;
    }
    qsort(ents, nents, sizeof(Ent), cmp);
}

static void parse_desc(void){
    for(int i = 0; i < nents; i++) if(!strcmp(ents[i].name, "desc.txt")){
        char *t = strndup((char*)ents[i].data, ents[i].size), *sv, *ln = strtok_r(t, "\n", &sv);
        int w, h; sscanf(ln, "%d %d %d", &w, &h, &FPS); if(FPS < 1) FPS = 30;
        while((ln = strtok_r(NULL, "\n", &sv))){
            char ty; Part *p = &parts[nparts];
            if(sscanf(ln, "%c %d %d %63s", &ty, &p->count, &p->pause, p->dir) == 4 && (ty=='p'||ty=='c')) nparts++;
        }
        return;
    }
    fprintf(stderr, "sin desc.txt\n"); exit(1);
}

static void draw(unsigned char *s, int w, int h){
    int bp = vi.bits_per_pixel / 8;
    int ox = ((int)vi.xres - w) / 2, oy = ((int)vi.yres - h) / 2;
    int x0 = ox < 0 ? -ox : 0, x1 = ox + w > (int)vi.xres ? (int)vi.xres - ox : w;
    int y0 = oy < 0 ? -oy : 0, y1 = oy + h > (int)vi.yres ? (int)vi.yres - oy : h;
    int rs = vi.red.offset, gs = vi.green.offset, bs = vi.blue.offset;
    for(int y = y0; y < y1; y++){
        unsigned char *row = fb + (size_t)(y + oy) * fi.line_length + (size_t)(x0 + ox) * bp;
        unsigned char *p = s + ((size_t)y * w + x0) * 4;
        if(bp == 4) for(int x = x0; x < x1; x++, p += 4, row += 4)
            *(uint32_t*)row = ((uint32_t)p[0] << rs) | ((uint32_t)p[1] << gs) | ((uint32_t)p[2] << bs);
        else if(bp == 2) for(int x = x0; x < x1; x++, p += 4, row += 2)
            *(uint16_t*)row = ((p[0]>>3)<<11) | ((p[1]>>2)<<5) | (p[2]>>3);
    }
}

static void show(int idx){
    int w, h, c; unsigned char *img = stbi_load_from_memory(ents[idx].data, ents[idx].size, &w, &h, &c, 4);
    if(!img) return;
    draw(img, w, h); stbi_image_free(img);
}

int main(int argc, char **argv){
    const char *zip = argc > 1 ? argv[1] : "/etc/bootanimation.zip";
    if(argc > 2) doneflag = argv[2];
    double maxs = argc > 3 ? atof(argv[3]) : 4.0;
    load_zip(zip); parse_desc();

    int tty = open("/dev/tty7", O_RDWR), prev = 1; struct vt_stat st;
    if(tty >= 0){
        if(ioctl(tty, VT_GETSTATE, &st) == 0) prev = st.v_active;
        ioctl(tty, VT_ACTIVATE, 7); ioctl(tty, VT_WAITACTIVE, 7);
        ioctl(tty, KDSETMODE, KD_GRAPHICS);
    }
    int fd = open("/dev/fb0", O_RDWR); if(fd < 0){ perror("/dev/fb0"); return 1; }
    ioctl(fd, FBIOGET_VSCREENINFO, &vi); ioctl(fd, FBIOGET_FSCREENINFO, &fi);
    fb = mmap(NULL, fi.smem_len, PROT_READ|PROT_WRITE, MAP_SHARED, fd, 0);
    if(fb == MAP_FAILED){ perror("mmap"); return 1; }
    memset(fb, 0, fi.smem_len);

    double start = now(); int stop = 0;
    for(int p = 0; p < nparts && !stop; p++){
        static int fr[1024]; int n = 0; char pre[80]; snprintf(pre, sizeof pre, "%s/", parts[p].dir);
        for(int i = 0; i < nents && n < 1024; i++)
            if(!strncmp(ents[i].name, pre, strlen(pre)) && strstr(ents[i].name, ".png")) fr[n++] = i;
        if(!n) continue;
        double dur = (double)n / FPS;
        for(int k = 0; !stop && (parts[p].count == 0 || k < parts[p].count); k++){
            double t0 = now(); int last = -1;
            for(;;){
                double el = now() - t0; if(el >= dur) break;
                if(done()){ stop = 1; break; }
                int i = (int)(el * FPS); if(i >= n) i = n - 1;
                if(i != last){ show(fr[i]); last = i; } else nap_ms(2);
            }
            if(stop) break;
            if(now() - start >= maxs){ stop = 1; break; }
            double pe = now() + (double)parts[p].pause / FPS;
            while(now() < pe){ if(done()){ stop = 1; break; } nap_ms(5); }
        }
    }
    memset(fb, 0, fi.smem_len);
    if(tty >= 0){
        ioctl(tty, KDSETMODE, KD_TEXT);
        if(prev != 7){ ioctl(tty, VT_ACTIVATE, prev); ioctl(tty, VT_WAITACTIVE, prev); }
        close(tty);
    }
    return 0;
}
