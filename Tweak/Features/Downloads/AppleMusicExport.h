#pragma once

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef UIViewController *_Nullable (^YTKACEPresenterProvider)(void);

// Main thread only. Adds finished audio downloads to the iPhone's Music library,
// one after another. The files stay in the YTKACE library.
FOUNDATION_EXPORT void YTKACEAddToAppleMusic(NSArray<NSURL *> *urls,
                                             YTKACEPresenterProvider presenter);
// Main thread only. Pairs with this iPhone and tests the connection.
FOUNDATION_EXPORT void YTKACESetUpAppleMusic(YTKACEPresenterProvider presenter);

NS_ASSUME_NONNULL_END
