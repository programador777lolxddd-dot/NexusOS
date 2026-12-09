#define _POSIX_C_SOURCE 200809L
#include <fcntl.h>
#include <linux/fb.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
static struct fb_var_screeninfo v;
static struct fb_fix_screeninfo f;
static unsigned char *fb;
static uint32_t color(unsigned r,unsigned g,unsigned b){
 return ((r*((1u<<v.red.length)-1)/255)<<v.red.offset)|((g*((1u<<v.green.length)-1)/255)<<v.green.offset)|((b*((1u<<v.blue.length)-1)/255)<<v.blue.offset);
}
static void rect(int x,int y,int w,int h,uint32_t c){
 unsigned n=v.bits_per_pixel/8;
 for(int j=y;j<y+h;j++)for(int i=x;i<x+w;i++){
 if(i<0||j<0||i>=(int)v.xres||j>=(int)v.yres)continue;
 size_t p=(size_t)(j+v.yoffset)*f.line_length+(size_t)(i+v.xoffset)*n;
 if(p+n<=f.smem_len)memcpy(fb+p,&c,n);
 }
}
static const unsigned char font[26][7]={
{14,17,17,31,17,17,17},{30,17,17,30,17,17,30},{14,17,16,16,16,17,14},{28,18,17,17,17,18,28},{31,16,16,30,16,16,31},{31,16,16,30,16,16,16},{14,17,16,23,17,17,15},{17,17,17,31,17,17,17},{14,4,4,4,4,4,14},{7,2,2,2,2,18,12},{17,18,20,24,20,18,17},{16,16,16,16,16,16,31},{17,27,21,21,17,17,17},{17,25,21,19,17,17,17},{14,17,17,17,17,17,14},{30,17,17,30,16,16,16},{14,17,17,17,21,18,13},{30,17,17,30,20,18,17},{15,16,16,14,1,1,30},{31,4,4,4,4,4,4},{17,17,17,17,17,17,14},{17,17,17,17,17,10,4},{17,17,17,21,21,27,17},{17,17,10,4,10,17,17},{17,17,10,4,4,4,4},{31,1,2,4,8,16,31}};
static void label(int x,int y,const char *s,uint32_t c){
 for(;*s;s++,x+=12)if(*s>='A'&&*s<='Z')for(int r=0;r<7;r++)for(int k=0;k<5;k++)if(font[*s-'A'][r]&(16>>k))rect(x+k*2,y+r*2,2,2,c);
}
int main(void){
 int fd=open("/dev/fb0",O_RDWR);
 if(fd<0)return 1;
 if(ioctl(fd,FBIOGET_FSCREENINFO,&f)||ioctl(fd,FBIOGET_VSCREENINFO,&v))return 1;
 if(v.bits_per_pixel!=16&&v.bits_per_pixel!=24&&v.bits_per_pixel!=32)return 1;
 fb=mmap(NULL,f.smem_len,PROT_READ|PROT_WRITE,MAP_SHARED,fd,0);
 if(fb==MAP_FAILED)return 1;
 int mouse=open("/dev/input/mice",O_RDONLY|O_NONBLOCK);
 int x=120,y=90,mx=v.xres/2,my=v.yres/2,drag=0,dx=0,dy=0;
 uint32_t white=color(241,245,249),accent=color(56,189,248);
 for(;;){
 unsigned char p[3];
 while(mouse>=0&&read(mouse,p,3)==3){
 mx+=(int8_t)p[1];my-=(int8_t)p[2];
 if(mx<0)mx=0;if(my<0)my=0;if(mx>=(int)v.xres)mx=v.xres-1;if(my>=(int)v.yres)my=v.yres-1;
 if(p[0]&1){if(!drag&&mx>=x&&mx<x+520&&my>=y&&my<y+28){drag=1;dx=mx-x;dy=my-y;}if(drag){x=mx-dx;y=my-dy;if(x<0)x=0;if(y<28)y=28;}}else drag=0;
 }
 rect(0,0,v.xres,v.yres,color(18,24,38));rect(0,0,v.xres,28,color(11,15,25));label(14,7,"NEXUSOS DESKTOP",accent);
 rect(x,y,520,300,color(28,35,52));rect(x,y,520,28,color(37,99,235));label(x+12,y+7,"SYSTEM MONITOR",white);
 label(x+20,y+48,"KERNEL LINUX AND BUSYBOX",accent);label(x+20,y+104,"ARRASTRA LA BARRA AZUL",white);label(x+20,y+132,"CON EL RATON",white);label(x+20,y+176,"TTY SHELL ACTIVA",accent);
 for(int i=0;i<12;i++)rect(mx,my+i,i/2+1,1,white);
 struct timespec ts={0,33000000};nanosleep(&ts,NULL);
 }
}
