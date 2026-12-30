#include <assert.h>
#include "Timing.h"
int main(void) {
    assert(frameAt(-1).phase==Idle);
    for(int ms=0;ms<39000;ms++) {
        Frame f=frameAt(ms/1000.);
        int s=ms/1000;
        assert(f.phase==(s<3?Ready:(s<13||(s>=16&&s<26)||s>=29)?Pull:Rest));
        assert(f.round==(s<3?0:s<16?1:s<29?2:3));
        int end=s<3?3:s<13?13:s<16?16:s<26?26:s<29?29:39;
        assert(f.seconds==end-s && f.progress>=0 && f.progress<1);
    }
    assert(frameAt(39).phase==Done && frameAt(40).seconds==0);
}
