#include "Mapped.c"
#include <assert.h>
static int enabled;
void cyc_render_set_compositor(CycCompositorFn f,void *u){assert(f==compose);enabled++;}
void cyc_video_set_mode(int m){assert(m==NES_VIDEO_16_9);enabled++;}
int cyc_render_line_scroll_x(int y){return 32;}
int cyc_render_line_scroll_y(int y){return y;}
uint16_t cyc_render_line_bg_table(int y){return 0;}
uint8_t cyc_render_line_mask(int y){return 8;}
uint8_t cyc_render_nametable(uint16_t a){return (a%1024>=960)?0:1+((a>>10)&1);}
uint8_t cyc_render_chr(uint16_t a){return ((a/16==1)==(a%16<8))?255:0;}
uint32_t cyc_render_color(int i){return i;}
int main(void){
 static uint32_t out[426*240],src[256*240];
 assert(enabled==(getenv("HARIKIRI_MAPPED_WIDE")?2:0));
 for(int y=0;y<240;y++)for(int i=0;i<256;i++)src[y*256+i]=i<224?1:2;
 src[111]=75;
 assert(compose(out,426,240,85,src,NULL));
 for(int y=0;y<240;y++){
 assert(!memcmp(src+y*256,out+y*426+85,1024));
 assert(out[y*426]==2 && out[y*426+53]==1 && out[y*426+425]==2);}
 assert(!compose(out,256,240,0,src,NULL));
}
