// The iPad's game also runs on a Mac. Two things are then not as on an iPad,
// and Godot (4.8) knows of neither.
//
// There is no screen to touch, though it is told there is one. The game itself
// is told the truth, in its environment, before it starts.
//
// And a Mac takes every key press back at once: UIKit says "cancelled" in the
// same moment as "began", and never "ended". Godot hears no "cancelled", so a
// key stayed down for good. When a key is really let go is told by the
// keyboard of GameController, and passed on to Godot as the end of the press.
#import <GameController/GameController.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

typedef void (*Presses)(id, SEL, NSSet<UIPress *> *, UIPressesEvent *);

static Presses godot_ended;
static __weak UIResponder *godot;  // who was told of the presses
static NSMutableDictionary<NSNumber *, UIPress *> *down;  // by key code

static void let_go(NSNumber *code) {
	UIPress *press = down[code];
	if (press == nil) {
		return;
	}
	[down removeObjectForKey:code];
	godot_ended(godot, @selector(pressesEnded:withEvent:), [NSSet setWithObject:press], nil);
}

static void let_all_go(void) {
	for (NSNumber *code in down.allKeys) {
		let_go(code);
	}
}

static void listen(void) {
	GCKeyboard.coalescedKeyboard.keyboardInput.keyChangedHandler =
			^(GCKeyboardInput *keyboard, GCControllerButtonInput *key, GCKeyCode code, BOOL pressed) {
				if (!pressed) {
					let_go(@(code));
				}
			};
}

@interface GlyphaMac : NSObject
@end

@implementation GlyphaMac

+ (void)load {
	if (!NSProcessInfo.processInfo.isiOSAppOnMac) {
		return;
	}
	setenv("GLYPHA_ON_MAC", "1", 1);

	down = [NSMutableDictionary dictionary];
	Class controller = NSClassFromString(@"GDTViewController");
	Method ended = class_getInstanceMethod(controller, @selector(pressesEnded:withEvent:));
	godot_ended = (Presses)method_getImplementation(ended);
	Method began = class_getInstanceMethod(controller, @selector(pressesBegan:withEvent:));
	Presses godot_began = (Presses)method_getImplementation(began);
	method_setImplementation(began, imp_implementationWithBlock(^(UIResponder *me, NSSet<UIPress *> *presses, UIPressesEvent *event) {
		godot = me;
		for (UIPress *press in presses) {
			if (press.key != nil) {
				down[@(press.key.keyCode)] = press;
			}
		}
		godot_began(me, @selector(pressesBegan:withEvent:), presses, event);
	}));

	NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
	[center addObserverForName:GCKeyboardDidConnectNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
		listen();
	}];
	// A key let go while another program is in front is not told.
	[center addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
		let_all_go();
	}];
}

@end
