typedef enum { Idle, Ready, Pull, Rest, Done } Phase;
typedef struct { Phase phase; int seconds, round; double progress; } Frame;

static Frame frameAt(double t) {
    if(t < 0) return (Frame){Idle,3,0,0};
    if(t >= 39) return (Frame){Done,0,3,1};
    int round = t < 3 ? 0 : 1 + (int)((t-3)/13);
    double elapsed = round ? t-3-(round-1)*13 : t;
    Phase phase = round == 0 ? Ready : elapsed < 10 ? Pull : Rest;
    if(phase == Rest) elapsed -= 10;
    int length = phase == Pull ? 10 : 3;
    return (Frame){phase,length-(int)elapsed,round,elapsed/length};
}
