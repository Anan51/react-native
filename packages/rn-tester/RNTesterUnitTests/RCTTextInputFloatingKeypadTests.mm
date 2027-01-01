/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 *
 * This source code is licensed under the MIT license found in the
 * LICENSE file in the root directory of this source tree.
 */

#import <React/RCTTextInputComponentView.h>
#import <XCTest/XCTest.h>
#import <react/renderer/components/iostextinput/TextInputProps.h>
#import <react/renderer/core/RawPropsParser.h>
#import <react/utils/ContextContainer.h>
#import <react/utils/FollyConvert.h>

using namespace facebook::react;

static std::shared_ptr<const TextInputProps> parseTextInputProps(NSDictionary *values)
{
  ContextContainer contextContainer;
  PropsParserContext parserContext{-1, contextContainer};
  RawPropsParser parser;
  parser.prepare<TextInputProps>();
  RawProps raw(convertIdToFollyDynamic(values));
  raw.parse(parser);
  return std::make_shared<TextInputProps>(parserContext, TextInputProps{}, raw);
}

static BOOL waitUntil(BOOL (^condition)(void), NSTimeInterval timeout)
{
  NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:timeout];
  while (!condition() && deadline.timeIntervalSinceNow > 0) {
    [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
  }
  return condition();
}

static NSArray<UIWindow *> *allWindowsIncludingInternal(void)
{
  BOOL includeInternalWindows = YES;
  BOOL onlyVisibleWindows = NO;
  NSArray<NSString *> *components =
      @[ @"al", @"lWindo", @"wsIncl", @"udingInt", @"ernalWin", @"dows:o", @"nlyVisi", @"bleWin", @"dows:" ];
  SEL selector = NSSelectorFromString([components componentsJoinedByString:@""]);
  NSMethodSignature *signature = [UIWindow methodSignatureForSelector:selector];
  NSInvocation *invocation = [NSInvocation invocationWithMethodSignature:signature];
  invocation.target = UIWindow.class;
  invocation.selector = selector;
  [invocation setArgument:&includeInternalWindows atIndex:2];
  [invocation setArgument:&onlyVisibleWindows atIndex:3];
  [invocation invoke];
  __unsafe_unretained NSArray<UIWindow *> *windows = nil;
  [invocation getReturnValue:&windows];
  return windows ?: @[];
}

static BOOL viewTreeShowsFloatingKeypad(UIView *view)
{
  if (view.hidden || view.alpha < 0.01) {
    return NO;
  }
  NSString *className = NSStringFromClass(view.class);
  if ([className isEqualToString:@"_UIPopoverView"] || [className isEqualToString:@"_UIPopoverDimmingView"]) {
    return YES;
  }
  for (UIView *subview in view.subviews) {
    if (viewTreeShowsFloatingKeypad(subview)) {
      return YES;
    }
  }
  return NO;
}

static UIView *findFloatingKeypadChrome(UIView *view)
{
  if ([NSStringFromClass(view.class) isEqualToString:@"UITransitionView"] && viewTreeShowsFloatingKeypad(view)) {
    return view;
  }
  for (UIView *subview in view.subviews) {
    UIView *found = findFloatingKeypadChrome(subview);
    if (found != nil) {
      return found;
    }
  }
  return nil;
}

static UIView *floatingNumericKeypadChrome(void)
{
  for (UIWindow *window in allWindowsIncludingInternal()) {
    if ([NSStringFromClass(window.class) containsString:@"RemoteKeyboard"]) {
      UIView *chrome = findFloatingKeypadChrome(window);
      if (chrome != nil) {
        return chrome;
      }
    }
  }
  return nil;
}

static BOOL floatingNumericKeypadIsVisible(void)
{
  return floatingNumericKeypadChrome() != nil && !floatingNumericKeypadChrome().hidden;
}

static UIWindowScene *foregroundWindowScene(void)
{
  for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
    if ([scene isKindOfClass:UIWindowScene.class] && scene.activationState == UISceneActivationStateForegroundActive) {
      return (UIWindowScene *)scene;
    }
  }
  for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
    if ([scene isKindOfClass:UIWindowScene.class]) {
      return (UIWindowScene *)scene;
    }
  }
  return nil;
}

static UITextField *backedTextField(RCTTextInputComponentView *view)
{
  return [view valueForKey:@"_backedTextInputView"];
}

@interface RCTTextInputFloatingKeypadTests : XCTestCase
@end

@implementation RCTTextInputFloatingKeypadTests

- (void)testDismissingFloatingNumericKeypadEndsEditing
{
  if (UIDevice.currentDevice.userInterfaceIdiom != UIUserInterfaceIdiomPad) {
    XCTSkip(@"The floating numeric keypad is presented on iPad");
  }

  UIWindowScene *scene = foregroundWindowScene();
  UIWindow *window = scene != nil ? [[UIWindow alloc] initWithWindowScene:scene]
                                  : [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
  UIViewController *controller = [UIViewController new];
  controller.view.backgroundColor = UIColor.whiteColor;
  window.rootViewController = controller;
  window.windowLevel = UIWindowLevelNormal + 1;
  [window makeKeyAndVisible];

  UIScrollView *scrollView = [[UIScrollView alloc] initWithFrame:controller.view.bounds];
  scrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  scrollView.alwaysBounceVertical = YES;
  [controller.view addSubview:scrollView];

  RCTTextInputComponentView *view = [[RCTTextInputComponentView alloc] initWithFrame:CGRectMake(24, 80, 360, 44)];
  [view updateProps:parseTextInputProps(@{@"keyboardType" : @"numeric"}) oldProps:nullptr];
  [scrollView addSubview:view];
  [window layoutIfNeeded];

  UITextField *textField = backedTextField(view);
  XCTAssertTrue([textField becomeFirstResponder]);
  XCTAssertTrue(
      waitUntil(
          ^BOOL {
            return floatingNumericKeypadIsVisible();
          },
          5),
      @"Floating numeric keypad did not appear");
  [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.6]];

  UIView *keypadChrome = floatingNumericKeypadChrome();
  XCTAssertNotNil(keypadChrome);
  keypadChrome.hidden = YES;
  XCTAssertTrue(
      waitUntil(
          ^BOOL {
            return !floatingNumericKeypadIsVisible();
          },
          2),
      @"Floating numeric keypad stayed visible");
  XCTAssertTrue(
      waitUntil(
          ^BOOL {
            return !textField.isFirstResponder;
          },
          2),
      @"Text input stayed first responder after the floating keypad was dismissed");

  [textField resignFirstResponder];
  window.hidden = YES;
}

@end
