// Minimal public API declarations for compiling without an Apple SDK.
typedef _Bool BOOL;
typedef struct CGPoint {double x,y;} CGPoint;
typedef struct CGSize {double width,height;} CGSize;
typedef struct CGRect {CGPoint origin; CGSize size;} CGRect;
typedef struct UIEdgeInsets {double top,left,bottom,right;} UIEdgeInsets;
@class NSString, NSDictionary;
@protocol UIApplicationDelegate
@end
@interface NSObject
+ (instancetype)new;
+ (instancetype)alloc;
- (id)retain;
@end
@interface NSString:NSObject
+ (instancetype)stringWithFormat:(NSString*)s,...;
@end
@interface UIResponder:NSObject @end
@interface UIApplication:UIResponder
+ (instancetype)sharedApplication;
@property BOOL idleTimerDisabled;
@end
extern int UIApplicationMain(int,char**,NSString*,NSString*);
extern double CACurrentMediaTime(void);
@interface NSUserDefaults:NSObject
+ (instancetype)standardUserDefaults;
- (BOOL)boolForKey:(id)key;
- (void)setBool:(BOOL)b forKey:(id)key;
@end
@interface NSTimer:NSObject
+ (instancetype)scheduledTimerWithTimeInterval:(double)t target:(id)obj selector:(SEL)sel userInfo:(id)info repeats:(BOOL)b;
- (void)invalidate;
@end
@interface UIColor:NSObject
+ (instancetype)colorWithRed:(double)r green:(double)g blue:(double)b alpha:(double)a;
+ (instancetype)colorWithWhite:(double)w alpha:(double)a;
+ (instancetype)whiteColor;
@property(readonly) void *CGColor;
@end
@interface UIFont:NSObject
+ (instancetype)systemFontOfSize:(double)s weight:(double)w;
@end
@interface UIImage:NSObject
+ (instancetype)systemImageNamed:(id)s;
@end
@interface UIScreen:NSObject
+ (instancetype)mainScreen;
@property(readonly) CGRect bounds;
@end
@interface CATransaction:NSObject
+ (void)begin;
+ (void)setDisableActions:(BOOL)b;
+ (void)commit;
@end
@interface CALayer:NSObject
+ (instancetype)layer;
@property double cornerRadius;
- (void)addSublayer:(id)layer;
@end
@interface CAShapeLayer:CALayer
@property void *path,*strokeColor,*fillColor;
@property double strokeEnd,lineWidth;
@end
@interface UIBezierPath:NSObject
+ (instancetype)bezierPathWithArcCenter:(CGPoint)p radius:(double)r startAngle:(double)a endAngle:(double)b clockwise:(BOOL)c;
@property(readonly) void *CGPath;
@end
@interface UIView:UIResponder
- (instancetype)initWithFrame:(CGRect)r;
@property CGRect frame;
@property(readonly) UIEdgeInsets safeAreaInsets;
@property(readonly) CALayer *layer;
@property(retain) UIColor *backgroundColor,*tintColor;
@property BOOL hidden;
- (void)addSubview:(id)v;
@end
@interface UIViewController:UIResponder
@property(readonly) UIView *view;
@end
@interface UIWindow:UIView
@property(retain) UIViewController *rootViewController;
- (void)makeKeyAndVisible;
@end
@interface UILabel:UIView
@property(retain) UIFont *font;
@property(retain) UIColor *textColor;
@property(copy) NSString *text;
@property long textAlignment,numberOfLines;
@property BOOL adjustsFontSizeToFitWidth;
@property double minimumScaleFactor;
@end
@interface UIButton:UIView
+ (instancetype)buttonWithType:(long)type;
@property(readonly) UILabel *titleLabel;
- (void)setTitle:(id)s forState:(unsigned long)n;
- (void)setImage:(id)s forState:(unsigned long)n;
- (void)setTitleColor:(id)s forState:(unsigned long)n;
- (void)addTarget:(id)t action:(SEL)a forControlEvents:(unsigned long)e;
@end
@interface AVSpeechSynthesisVoice:NSObject
+ (instancetype)voiceWithLanguage:(id)s;
@end
@interface AVSpeechUtterance:NSObject
+ (instancetype)speechUtteranceWithString:(id)s;
@property(retain) AVSpeechSynthesisVoice *voice;
@end
@interface AVSpeechSynthesizer:NSObject
- (BOOL)stopSpeakingAtBoundary:(long)n;
- (void)speakUtterance:(id)u;
@end
