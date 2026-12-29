TARGET := iphone:clang:9.3:8.0
ARCHS := armv7 arm64
FINALPACKAGE := 1

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME := BitChordClassic

BitChordClassic_FILES := \
	Sources/App/main.m \
	Sources/App/BCLAppDelegate.m \
	Sources/Models/BCLModels.m \
	Sources/Services/BCLL10n.m \
	Sources/Services/BCLStore.m \
	Sources/Services/BCLImageLoader.m \
	Sources/Services/BCLLocalAudioProxy.m \
	Sources/Services/BCLInnerTubeClient.m \
	Sources/Services/BCLJioSaavnService.m \
	Sources/Services/BCLLyricsService.m \
	Sources/Services/BCLAudioPlayer.m \
	Sources/UI/BCLTheme.m \
	Sources/UI/BCLMiniPlayerBar.m \
	Sources/UI/BCLTrackCell.m \
	Sources/UI/BCLMainTabBarController.m \
	Sources/UI/BCLHomeViewController.m \
	Sources/UI/BCLSearchViewController.m \
	Sources/UI/BCLLibraryViewController.m \
	Sources/UI/BCLCollectionViewController.m \
	Sources/UI/BCLSettingsViewController.m \
	Sources/UI/BCLNowPlayingViewController.m

BitChordClassic_FRAMEWORKS := UIKit Foundation AVFoundation MediaPlayer CoreGraphics QuartzCore Security WebKit
BitChordClassic_CFLAGS := -fobjc-arc -ISources/App -ISources/Models -ISources/Services -ISources/UI -Wno-deprecated-declarations
BitChordClassic_LDFLAGS := -lc++ -lc++abi

include $(THEOS_MAKE_PATH)/application.mk
