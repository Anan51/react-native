/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 *
 * This source code is licensed under the MIT license found in the
 * LICENSE file in the root directory of this source tree.
 */

#import <UIKit/UIKit.h>
#import <XCTest/XCTest.h>

#import <React/RCTDisplayLink.h>
#import <React/RCTTiming.h>

static const NSTimeInterval kSampleDuration = 0.25;
static const NSUInteger kMaxAnimationFramesInSample = 40;

@interface RCTTimingInactiveTests : XCTestCase <RCTTimingDelegate>
@end

@implementation RCTTimingInactiveTests {
  RCTTiming *_timing;
  RCTDisplayLink *_displayLink;
  NSUInteger _callbackCount;
  NSUInteger _nextCallbackID;
  BOOL _loopAnimationFrames;
  XCTestExpectation *_timeoutFired;
}

- (void)setUp
{
  [super setUp];
  _callbackCount = 0;
  _nextCallbackID = 1;
  _loopAnimationFrames = NO;
  _timing = [[RCTTiming alloc] initWithDelegate:self];
  _displayLink = [[RCTDisplayLink alloc] initWithFrameUpdateObserver:_timing];
  [_displayLink addToRunLoop:[NSRunLoop mainRunLoop]];
}

- (void)tearDown
{
  _loopAnimationFrames = NO;
  [_displayLink invalidate];
  _displayLink = nil;
  [_timing invalidate];
  _timing = nil;
  [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
  [super tearDown];
}

- (void)callTimers:(NSArray<NSNumber *> *)timers
{
  _callbackCount += timers.count;
  if (_timeoutFired != nil && !_loopAnimationFrames) {
    [_timeoutFired fulfill];
  }
  if (_loopAnimationFrames) {
    _nextCallbackID += 1;
    [_timing createTimerForNextFrame:@(_nextCallbackID) duration:0 jsSchedulingTime:nil repeats:NO];
  }
}

- (void)immediatelyCallTimer:(NSNumber *)callbackID
{
  [self callTimers:@[ callbackID ]];
}

- (void)callIdleCallbacks:(NSNumber *)absoluteFrameStartMS
{
}

- (void)spinRunLoopFor:(NSTimeInterval)duration
{
  NSDate *end = [NSDate dateWithTimeIntervalSinceNow:duration];
  NSRunLoop *runLoop = [NSRunLoop mainRunLoop];
  while ([end timeIntervalSinceNow] > 0) {
    [runLoop runMode:NSDefaultRunLoopMode beforeDate:end];
  }
}

- (NSUInteger)animationFrameCallbacksDuring:(NSTimeInterval)duration
{
  _loopAnimationFrames = YES;
  _callbackCount = 0;
  [_timing createTimerForNextFrame:@(_nextCallbackID) duration:0 jsSchedulingTime:nil repeats:NO];
  NSTimeInterval start = [NSDate timeIntervalSinceReferenceDate];
  [self spinRunLoopFor:duration];
  NSTimeInterval elapsed = [NSDate timeIntervalSinceReferenceDate] - start;
  NSUInteger count = _callbackCount;
  NSUInteger rate = elapsed > 0 ? (NSUInteger)llround((double)count / elapsed) : 0;
  NSLog(@"rAF callbacks=%lu in %.3fs (%lu/s)", (unsigned long)count, elapsed, (unsigned long)rate);
  _loopAnimationFrames = NO;
  return count;
}

- (void)testAnimationFrameRateWhileInactiveDoesNotSpin
{
  [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationWillResignActiveNotification object:nil];

  NSUInteger count = [self animationFrameCallbacksDuring:kSampleDuration];
  XCTAssertGreaterThan(count, 0u);
  XCTAssertLessThan(
      count,
      kMaxAnimationFramesInSample,
      @"requestAnimationFrame spun while the app was inactive (%lu callbacks in %.2fs)",
      (unsigned long)count,
      kSampleDuration);
}

- (void)testTimeoutStillFiresWhileInactive
{
  [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationWillResignActiveNotification object:nil];

  _timeoutFired = [self expectationWithDescription:@"timeout"];
  [_timing createTimerForNextFrame:@1 duration:0.05 jsSchedulingTime:nil repeats:NO];
  [self waitForExpectationsWithTimeout:1 handler:nil];
}

- (void)testAnimationFrameRateInBackgroundDoesNotSpin
{
  [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidEnterBackgroundNotification object:nil];

  NSUInteger count = [self animationFrameCallbacksDuring:kSampleDuration];
  XCTAssertGreaterThan(count, 0u);
  XCTAssertLessThan(
      count,
      kMaxAnimationFramesInSample,
      @"requestAnimationFrame spun in the background (%lu callbacks in %.2fs)",
      (unsigned long)count,
      kSampleDuration);
}

- (void)testTimeoutStillFiresInBackground
{
  [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidEnterBackgroundNotification object:nil];

  _timeoutFired = [self expectationWithDescription:@"timeout"];
  [_timing createTimerForNextFrame:@1 duration:0.05 jsSchedulingTime:nil repeats:NO];
  [self waitForExpectationsWithTimeout:1 handler:nil];
}

@end
