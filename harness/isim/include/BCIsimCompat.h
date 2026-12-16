#pragma once
#include <sys/time.h>
#import <Foundation/Foundation.h>
#import <Foundation/NSURLSession.h>
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
@interface NSURL (BCIsimCompat)
@property (nonatomic, readonly, copy) NSString *password;
@end
@interface NSURLSessionConfiguration (BCIsimCompat)
@property (nonatomic, copy) NSDictionary *connectionProxyDictionary;
@end
@interface UINavigationBar (BCIsimCompat)
@property (nonatomic, strong) UIImage *shadowImage;
@end
@interface NSDate (BCIsimCompat)
+ (NSTimeInterval)timeIntervalSinceReferenceDate;
@end
@class AVSpeechUtterance;
@protocol AVSpeechSynthesizerDelegate;
@interface AVSpeechSynthesizer : NSObject
@property (nonatomic, weak) id<AVSpeechSynthesizerDelegate> delegate;
@property (nonatomic, readonly, getter=isSpeaking) BOOL speaking;
- (void)speakUtterance:(AVSpeechUtterance *)utterance;
- (BOOL)stopSpeakingAtBoundary:(NSInteger)boundary;
- (BOOL)pauseSpeakingAtBoundary:(NSInteger)boundary;
- (BOOL)continueSpeaking;
@end
@interface AVSpeechUtterance : NSObject
@property (nonatomic, copy) NSString *speechString;
@property (nonatomic, strong) id voice;
@property (nonatomic) float rate;
@property (nonatomic) float pitchMultiplier;
@property (nonatomic) float volume;
+ (instancetype)speechUtteranceWithString:(NSString *)string;
- (instancetype)initWithString:(NSString *)string;
@end
@interface AVSpeechSynthesisVoice : NSObject
@property (nonatomic, readonly, copy) NSString *language;
+ (instancetype)voiceWithLanguage:(NSString *)language;
@end
#define kCFStreamPropertySOCKSProxyHost ((CFStringRef)@"kCFStreamPropertySOCKSProxyHost")
#define kCFStreamPropertySOCKSProxyPort ((CFStringRef)@"kCFStreamPropertySOCKSProxyPort")
#define kCFStreamPropertySOCKSVersion ((CFStringRef)@"kCFStreamPropertySOCKSVersion")
#define kCFStreamSocketSOCKSVersion5 ((CFStringRef)@"kCFStreamSocketSOCKSVersion5")
@interface AVSpeechSynthesizer (BCIsimCompat)
@property (nonatomic, readonly, getter=isPaused) BOOL paused;
@end
@interface AVSpeechSynthesisVoice (BCIsimCompat)
@property (nonatomic, readonly, copy) NSString *identifier;
+ (NSArray *)speechVoices;
@end
@interface NSBundle (BCIsimCompat)
- (NSString *)pathForResource:(NSString *)name ofType:(NSString *)ext
    inDirectory:(NSString *)subpath;
@end
#define AVSpeechUtteranceDefaultSpeechRate 0.5f
#define AVSpeechBoundaryImmediate 0
#define AVSpeechBoundaryWord 1
#define NSShiftJISStringEncoding 8
