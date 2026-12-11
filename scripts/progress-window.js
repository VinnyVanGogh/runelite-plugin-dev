// The "RuneLite Dev" loading window: a small native panel, JXA + the ObjC
// bridge, so no Xcode and no dependency. Started by scripts/dev-loader.sh:
//
//   osascript -l JavaScript progress-window.js <status file> <icon> <title> <log> [fail-close seconds]
//
// It only reads. The loader rewrites <status file> at every step:
//
//   state=building|done|failed   percent=0..100   text=one line   log=path
//
// building: shows text and the bar. done: closes. failed: shows the text (the
// failing plugin) and a "Show log" button that opens <log>, then closes itself
// after <fail-close seconds> (default 20); closing the window ends this process
// sooner. As a backstop it also closes 60 seconds after the loader said it was
// starting the client, and 30 minutes after it opened at all, so a loader that
// died without a word cannot leave it up forever.

ObjC.import('Cocoa');

function readStatus(path) {
	var raw = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null);
	var out = {};
	if (!raw || raw.isNil()) return out;
	ObjC.unwrap(raw).split('\n').forEach(function (line) {
		var i = line.indexOf('=');
		if (i > 0) out[line.slice(0, i)] = line.slice(i + 1);
	});
	return out;
}

function run(argv) {
	var statusFile = argv[0] || '';
	var iconPath = argv[1] || '';
	var title = argv[2] || 'RuneLite Dev';
	var logPath = argv[3] || '';
	var failClose = parseFloat(argv[4]);
	if (isNaN(failClose) || failClose <= 0) failClose = 20; // seconds the failure stays up
	var failedAt = 0;
	var startedAt = Date.now();
	var startingSince = 0;

	$.NSApplication.sharedApplication;
	// Accessory: no Dock icon of its own. The Dock icon belongs to the client.
	$.NSApp.setActivationPolicy($.NSApplicationActivationPolicyAccessory);

	var W = 420, H = 130;
	var win = $.NSWindow.alloc.initWithContentRectStyleMaskBackingDefer(
		$.NSMakeRect(0, 0, W, H),
		$.NSWindowStyleMaskTitled | $.NSWindowStyleMaskClosable,
		$.NSBackingStoreBuffered, false);
	win.title = title;
	win.releasedWhenClosed = false;
	win.level = $.NSFloatingWindowLevel;
	win.center;
	var content = win.contentView;

	var icon = $.NSImageView.alloc.initWithFrame($.NSMakeRect(20, 40, 56, 56));
	if (iconPath && $.NSFileManager.defaultManager.fileExistsAtPath(iconPath)) {
		var img = $.NSImage.alloc.initWithContentsOfFile(iconPath);
		if (img && !img.isNil()) icon.image = img;
	}
	content.addSubview(icon);

	var label = $.NSTextField.labelWithString('Updating plugins');
	label.frame = $.NSMakeRect(92, 68, W - 112, 22);
	label.lineBreakMode = $.NSLineBreakByTruncatingTail;
	content.addSubview(label);

	var bar = $.NSProgressIndicator.alloc.initWithFrame($.NSMakeRect(92, 44, W - 112, 20));
	bar.style = $.NSProgressIndicatorStyleBar;
	bar.indeterminate = false;
	bar.minValue = 0;
	bar.maxValue = 100;
	bar.doubleValue = 0;
	content.addSubview(bar);

	var button = $.NSButton.alloc.initWithFrame($.NSMakeRect(W - 112, 8, 92, 28));
	button.title = 'Show log';
	button.bezelStyle = $.NSBezelStyleRounded;
	button.hidden = true;
	content.addSubview(button);

	var failed = false;
	ObjC.registerSubclass({
		name: 'DevLoaderProgress',
		methods: {
			'tick:': {
				types: ['void', ['id']],
				implementation: function () {
					var s = readStatus(statusFile);
					var state = s.state || 'building';
					if (s.text) label.stringValue = s.text;
					var pct = parseFloat(s.percent);
					if (!isNaN(pct)) bar.doubleValue = Math.max(0, Math.min(100, pct));
					if (state === 'done') {
						$.NSApp.terminate(null);
						return;
					}
					if (state === 'failed' && !failed) {
						failed = true;
						failedAt = Date.now();
						button.hidden = false;
						bar.hidden = true;
						win.title = title + ' - could not start';
					}
					if (s.text && s.text.indexOf('Starting') === 0) {
						if (!startingSince) startingSince = Date.now();
						if (Date.now() - startingSince > 60000) $.NSApp.terminate(null);
					}
					// The failure stays up failClose seconds (Board 2026-12-11), then closes itself.
					if (failed && Date.now() - failedAt > failClose * 1000) $.NSApp.terminate(null);
					if (!failed && Date.now() - startedAt > 30 * 60000) $.NSApp.terminate(null);
				}
			},
			'showLog:': {
				types: ['void', ['id']],
				implementation: function () {
					if (logPath) $.NSWorkspace.sharedWorkspace.openFile(logPath);
				}
			},
			'applicationShouldTerminateAfterLastWindowClosed:': {
				types: ['bool', ['id']],
				implementation: function () { return true; }
			}
		}
	});
	var handler = $.DevLoaderProgress.alloc.init;
	button.target = handler;
	button.action = 'showLog:';
	$.NSApp.delegate = handler;
	$.NSTimer.scheduledTimerWithTimeIntervalTargetSelectorUserInfoRepeats(0.25, handler, 'tick:', $(), true);

	win.makeKeyAndOrderFront(null);
	$.NSApp.activateIgnoringOtherApps(true);
	$.NSApp.run;
}
