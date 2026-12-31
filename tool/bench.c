#include "tinyasr.h"
#include <stdio.h>
#include <stdlib.h>

// Read 16 kHz mono float32 PCM on stdin. Reuse one model across speech turns.
int main(int argc,char **argv) {
    if (argc != 5) return 2;
    char err[512];
    tinyasr_models *m = tinyasr_load_file(argv[1],argv[3],err,512);
    if (!m) { fprintf(stderr,"%s\n",err); return 1; }
    tinyasr_set_threads(m,2);
    int eco = atoi(argv[4]), quiet = 0, frames = 0;
    tinyasr_session *s = NULL;
    float buf[1600];
    size_t n;
    while ((n = fread(buf,4,1600,stdin))) {
        if (!s) s = tinyasr_session_new(m,argv[2],NULL,eco?1:4,eco,err,512);
        if (!s) { fprintf(stderr,"%s\n",err); return 2; }
        puts(tinyasr_session_push(s,buf,n));
        double sum=0;
        for (int i=0;i<n;i++) sum+=buf[i]*buf[i];
        quiet = sum/n < 0.00002 ? quiet+1 : 0;
        if (++frames >= 200 || quiet >= 12) {
            puts(tinyasr_session_finish(s));
            tinyasr_session_free(s);
            s=NULL;
            frames=quiet=0;
        }
    }
    if (s) { puts(tinyasr_session_finish(s)); tinyasr_session_free(s); }
    tinyasr_free(m);
}
