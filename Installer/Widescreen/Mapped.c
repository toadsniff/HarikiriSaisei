#include "cyc_render.h"
#include "cyc_video.h"
#include "mod_runtime.h"
#include <stdlib.h>
#include <string.h>

static uint32_t sample(int x,int y,int table){
    x &= 511;
    int base=0x2000+(x>>8)*1024+(y/240)*2048;
    int tx=(x&255)/8, ty=(y%240)/8;
    int tile=cyc_render_nametable(base+32*ty+tx);
    int a=cyc_render_nametable(base+960+8*(ty/4)+tx/4);
    int pal=(a>>((ty&2)*2+(tx&2)))&3;
    int p=table+tile*16+(y%8), bit=7-(x&7);
    int c=((cyc_render_chr(p)>>bit)&1)|(((cyc_render_chr(p+8)>>bit)&1)<<1);
    return cyc_render_color(c?4*pal+c:0);
}
static int compose(uint32_t *out,int w,int h,int origin,const uint32_t *src,void *ctx){
    (void)ctx;
    if(w!=426 || h!=240 || origin!=85)return 0;
    int drawn=0;
    for(int row=0;row<h;row++){
        uint32_t *dst=out+w*row;
        const uint32_t *line=src+256*row;
        memcpy(dst+origin,line,256*sizeof(*line));
        int sx=cyc_render_line_scroll_x(row),sy=cyc_render_line_scroll_y(row);
        int table=cyc_render_line_bg_table(row);
        if(sy<0||sy>=480||(cyc_render_line_mask(row)&9)!=8)continue;
        // Decline seams where the final bank or palette differs from the rendered one.
        for(int side=0;side<2;side++){
            int start=side?240:8, matches=0;
            for(int i=start;i<start+8;i++)matches+=sample(sx+i,sy,table)==line[i];
            if(matches<6)continue;
            for(int i=0;i<origin;i++){
                int col=side?origin+256+i:i;
                dst[col]=sample(sx+col-origin,sy,table);
            }
            drawn++;
        }
    }
    return drawn!=0;
}
NES_MOD_CONSTRUCTOR(harikiri_mapped_init){
    const char *setting=getenv("HARIKIRI_MAPPED_WIDE");
    if(setting && strcmp(setting,"1")==0){
        cyc_render_set_compositor(compose,NULL);
        cyc_video_set_mode(NES_VIDEO_16_9);
    }
}
