#ifdef CROSS_BUILD
#import "Interfaces.h"
#else
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#endif
#include "Timing.h"

@interface Dragtimer : UIResponder <UIApplicationDelegate>
@property(nonatomic,retain) UIWindow *window;
@end

@implementation Dragtimer
static UILabel *digits, *heading, *note, *secondsLabel, *stepLabel;
static UIButton *action, *audio, *skip;
static CAShapeLayer *arc;
static UIColor *teal, *amber, *ink, *surface;
static AVSpeechSynthesizer *speech;
static NSTimer *timer;
static double start, suspended;
static Frame current;
static BOOL muted;

static UILabel *label(UIView *view, CGRect rect, double size, double weight) {
    UILabel *v = [[UILabel alloc] initWithFrame:rect];
    v.font = [UIFont systemFontOfSize:size weight:weight];
    v.textAlignment = 1;
    v.adjustsFontSizeToFitWidth = 1;
    v.minimumScaleFactor = .65;
    v.textColor = teal;
    [view addSubview:v];
    return v;
}
static UIButton *button(UIView *view, CGRect rect, id target, SEL selector, double size) {
    UIButton *b = [UIButton buttonWithType:1];
    b.frame = rect;
    b.titleLabel.font = [UIFont systemFontOfSize:size weight:.5];
    [b setTitleColor:teal forState:0];
    [b addTarget:target action:selector forControlEvents:64];
    [view addSubview:b];
    return b;
}
static void say(NSString *text) {
    [speech stopSpeakingAtBoundary:0];
    if(muted || !text) return;
    AVSpeechUtterance *line = [AVSpeechUtterance speechUtteranceWithString:text];
    line.voice = [AVSpeechSynthesisVoice voiceWithLanguage:@"sv-SE"];
    [speech speakUtterance:line];
}
- (void)updateAudio {
    [audio setTitle:muted ? @"  LJUD AV" : @"  LJUD PÅ" forState:0];
    [audio setImage:[UIImage systemImageNamed:muted ? @"speaker.slash.fill" : @"speaker.wave.3.fill"] forState:0];
}
- (void)toggle {
    muted = !muted;
    [[NSUserDefaults standardUserDefaults] setBool:muted forKey:@"muted"];
    [self updateAudio];
    say(muted ? 0 : @"Ljud på");
}
- (void)render:(Frame)f {
    BOOL change = current.phase != f.phase || current.round != f.round;
    UIColor *color = f.phase == Rest ? amber : teal;
    [CATransaction begin];
    [CATransaction setDisableActions:1];
    arc.strokeColor = color.CGColor;
    arc.strokeEnd = f.progress;
    [CATransaction commit];
    if(change || current.seconds != f.seconds)
        digits.text = f.phase == Done ? @"✓" : [NSString stringWithFormat:@"%d",f.seconds];
    current = f;
    if(!change) return;
    digits.textColor = heading.textColor = color;
    secondsLabel.hidden = f.phase == Done;
    action.backgroundColor = f.phase == Idle || f.phase == Done ? teal : ink;
    stepLabel.text = f.phase == Done ? @"3 AV 3 KLARA" : f.phase == Idle || f.phase == Ready ? @"3 DRAG · 36 SEK" : [NSString stringWithFormat:@"DRAG %d AV 3",f.round];
    [action setTitleColor:[UIColor whiteColor] forState:0];
    skip.hidden = f.phase != Ready;
    audio.hidden = f.phase == Done;
    NSString *title = @"Avsluta övningen";
    NSString *cue = 0;
    note.text = @"";
    switch(f.phase) {
        case Idle:
            heading.text = @"Redo att börja";
            note.text = @"3 drag à 10 sekunder\n3 sekunders vila mellan dragen";
            title = @"Starta övningen";
            break;
        case Ready:
            heading.text = @"Gör dig redo";
            note.text = @"Sitt eller stå med rak rygg.\nHåll i handtaget och placera\nmunskärmen bakom läpparna.";
            break;
        case Pull:
            heading.text = @"Dra";
            cue = @"Dra";
            note.text = @"Håll draget tills timern växlar.";
            break;
        case Rest:
            heading.text = @"Vila";
            cue = @"Vila";
            note.text = @"Slappna av tills nästa drag.";
            break;
        case Done:
            heading.text = @"Bra jobbat!";
            note.text = @"Du har gjort alla tre dragen.";
            cue = @"Bra jobbat!";
            title = @"Klar";
            break;
    }
    [action setTitle:title forState:0];
    say(cue);
    if(f.phase == Idle || f.phase == Done) {
        [timer invalidate];
        timer = 0;
        [UIApplication sharedApplication].idleTimerDisabled = 0;
    }
}
- (void)tick:(NSTimer *)sender {
    if(!suspended) [self render:frameAt(CACurrentMediaTime()-start)];
}
- (void)beginPull {
    if(current.phase != Ready || !timer) return;
    start = CACurrentMediaTime()-3;
    [self tick:timer];
}
- (void)press {
    if(current.phase != Idle) {
        [self render:frameAt(-1)];
        return;
    }
    [UIApplication sharedApplication].idleTimerDisabled = 1;
    start = CACurrentMediaTime();
    timer = [NSTimer scheduledTimerWithTimeInterval:1.0/30 target:self selector:@selector(tick:) userInfo:0 repeats:1];
    [self tick:timer];
}
- (void)applicationWillResignActive:(UIApplication *)app {
    if(timer) { suspended = CACurrentMediaTime(); say(0); }
}
- (void)applicationDidBecomeActive:(UIApplication *)app {
    if(suspended) {
        start += CACurrentMediaTime()-suspended;
        suspended = 0;
        if(timer) say(current.phase == Pull ? @"Dra" : current.phase == Rest ? @"Vila" : 0);
    }
}
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)options {
    CGRect bounds = [UIScreen mainScreen].bounds;
    self.window = [[UIWindow alloc] initWithFrame:bounds];
    UIViewController *vc = [UIViewController new];
    self.window.rootViewController = vc;
    UIView *v = vc.view;
    v.backgroundColor = [UIColor colorWithRed:.96 green:.97 blue:.95 alpha:1];
    [self.window makeKeyAndVisible];
    UIEdgeInsets safe = self.window.safeAreaInsets;
    double w = bounds.size.width, h = bounds.size.height-safe.bottom;
    double y = safe.top + 22;
    double d = __builtin_fmin(w*.69, __builtin_fmin((h-y)*.38,h-y-390)), x = w/2;
    d = __builtin_fmax(114,d);
    teal = [[UIColor colorWithRed:.08 green:.38 blue:.34 alpha:1] retain];
    amber = [[UIColor colorWithRed:.64 green:.34 blue:.12 alpha:1] retain];
    ink = [[UIColor colorWithRed:.11 green:.18 blue:.17 alpha:1] retain];
    surface = [[UIColor colorWithRed:.89 green:.93 blue:.90 alpha:1] retain];
    speech = [AVSpeechSynthesizer new];
    muted = [[NSUserDefaults standardUserDefaults] boolForKey:@"muted"];
    UILabel *brand = label(v,(CGRect){{22,y},{w-44,32}},21,.6);
    brand.text = @"Dragtimer";
    brand.textAlignment = 0;
    brand.textColor = ink;
    stepLabel = label(v,(CGRect){{22,y+35},{w-44,24}},13,.6);
    stepLabel.textAlignment = 0;
    heading = label(v,(CGRect){{18,y+66},{w-36,46}},32,.6);
    double ringTop = y+120;
    UIBezierPath *path = [UIBezierPath bezierPathWithArcCenter:(CGPoint){x,ringTop+d/2} radius:d*.46 startAngle:-1.57079632679 endAngle:4.71238898038 clockwise:1];
    for(int i=0;i<2;i++) {
        arc = [CAShapeLayer layer];
        arc.path = path.CGPath;
        arc.fillColor = 0;
        arc.lineWidth = d*.035;
        arc.strokeColor = surface.CGColor;
        [v.layer addSublayer:arc];
    }
    digits = label(v,(CGRect){{0,ringTop+d*.15},{w,d*.65}},d*.40,.6);
    secondsLabel = label(v,(CGRect){{0,ringTop+d*.71},{w,d*.12}},14,.4);
    secondsLabel.text = @"sek";
    note = label(v,(CGRect){{24,ringTop+d+10},{w-48,70}},16,.3);
    note.textColor = ink;
    note.numberOfLines = 0;
    action = button(v,(CGRect){{20,h-74},{w-40,56}},self,@selector(press),19);
    action.backgroundColor = ink;
    action.layer.cornerRadius = 28;
    [action setTitleColor:[UIColor whiteColor] forState:0];
    audio = button(v,(CGRect){{20,h-132},{w-40,46}},self,@selector(toggle),16);
    audio.tintColor = teal;
    audio.backgroundColor = surface;
    audio.layer.cornerRadius = 23;
    [self updateAudio];
    skip = button(v,(CGRect){{x-75,h-180},{150,42}},self,@selector(beginPull),16);
    [skip setTitle:@"Starta nu" forState:0];
    current.phase = Done;
    [self render:frameAt(-1)];
    return 1;
}
@end
int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc,argv,0,@"Dragtimer"); }
}
