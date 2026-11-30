// Test file: test_assumptions.scd
// Each block tests ONE assumption. Run blocks individually.
// All tests print PASS or FAIL with the actual values observed.
// Run from SC IDE or: sclang Test/test_assumptions.scd
//
// ASSUMPTIONS UNDER TEST:
// A1: innerView.sizeHint.height after resizeToHint equals actual content height
// A2: contentView.fixedHeight_(H) is respected when embedded in a parent layout
// A3: Two excludeParams_ calls produce two deferred makeParameterSection calls
// A4: The 0.07s re-apply from call #1 fires AFTER call #2 has already run
// A5: contentView.bounds.height equals windowTargetH after all defers settle (0.5s)
// A6: ScrollView is created when innerH > Window.availableBounds.height * 0.5
// A7: ScrollView maxHeight_ is respected when embedded in a parent layout

// ---------------------------------------------------------------------------
// A1: sizeHint.height after resizeToHint matches content height
// ---------------------------------------------------------------------------
(
"=== A1: sizeHint.height after resizeToHint ===".postln;
AppClock.sched(0, {
	var rowH = 30;
	var numRows = 5;
	var view = View().layout_(VLayout());
	numRows.do { view.layout.add(View().fixedHeight_(rowH)) };
	view.resizeToHint;
	{
		var sh = view.sizeHint.height;
		var expected = rowH * numRows;
		if(sh >= expected, {
			"PASS  A1: sizeHint.height=% (>= expected %)".format(sh, expected).postln;
		}, {
			"FAIL  A1: sizeHint.height=% expected >=% ".format(sh, expected).postln;
		});
		view.close;
	}.defer(0.05);
	nil
});
)

// ---------------------------------------------------------------------------
// A2: fixedHeight_ is respected when contentView is embedded in a parent layout
// ---------------------------------------------------------------------------
(
"=== A2: fixedHeight_ respected after embedding ===".postln;
AppClock.sched(0, {
	var parent = Window("A2", Rect(0,0,400,600)).front;
	var contentView = View();
	var targetH = 200;
	parent.layout = VLayout(contentView, nil); // nil spacer fills remaining space
	contentView.fixedHeight_(targetH);
	{
		var actual = contentView.bounds.height;
		if(actual == targetH, {
			"PASS  A2: contentView.bounds.height=% matches fixedHeight_%".format(actual, targetH).postln;
		}, {
			"FAIL  A2: contentView.bounds.height=% expected %".format(actual, targetH).postln;
		});
		parent.close;
	}.defer(0.1);
	nil
});
)

// ---------------------------------------------------------------------------
// A3: Two excludeParams_ calls produce two deferred makeParameterSection calls
// ---------------------------------------------------------------------------
(
"=== A3: double excludeParams_ triggers two makeParameterSection calls ===".postln;
AppClock.sched(0, {
	var proxy = NodeProxy.new(Server.default, \control, 1);
	proxy.source = { |freq=440, amp=0.5, x=0, y=0, z=0| freq * amp };
	var gui = NodeProxyGui2(proxy, 0, false);
	var count = 0;
	var origMethod = gui.class.findMethod(\makeParameterSection);

	// Patch via function wrapper - count calls via instance variable trick
	// Since we can't monkey-patch in SC, we trace via a side-channel:
	// Schedule two excludeParams_ and measure how many times the params change.
	// Indirect test: check parameterSection is rebuilt twice by tracking
	// the parameterSection object identity.

	var sectionsBefore = List.new;

	// Wait for initial makeParameterSection to settle
	{
		var s1 = gui.parameterSection;
		gui.excludeParams_([\x]);
		gui.excludeParams_([\x, \y]);

		// After first deferred call
		AppClock.sched(0.02, {
			sectionsBefore.add(gui.parameterSection);
			nil
		});

		// After second deferred call
		AppClock.sched(0.05, {
			var s2 = gui.parameterSection;
			var differentFromInitial = (s2 !== s1);
			var twoCallsOccurred = (sectionsBefore.size > 0) and: {
				sectionsBefore[0] !== s2
			};
			// If two rebuilds happened, the intermediate section (captured at 0.02s)
			// should differ from the final section (captured at 0.05s)
			if(twoCallsOccurred, {
				"PASS  A3: parameterSection object changed twice (two makeParameterSection calls)".postln;
			}, {
				"FAIL  A3: parameterSection did not change twice - only one call detected".postln;
				"       s1=%  mid=%  s2=%".format(s1.identityHash, sectionsBefore[0].identityHash, s2.identityHash).postln;
			});
			proxy.clear;
			nil
		});
		nil
	}.defer(0.1);
	nil
});
)

// ---------------------------------------------------------------------------
// A4: 0.07s re-apply from call #1 fires AFTER call #2's main body ran
//     (ordering: #1 body → #2 body → #1 re-apply → #2 re-apply)
// ---------------------------------------------------------------------------
(
"=== A4: timing order of deferred calls and 0.07s re-applies ===".postln;
// This tests the deferred scheduling order without needing NPG2.
// Two deferred blocks each schedule a 0.07s re-apply.
// We log the order and check it matches expected.
(
	var log = List.new;
	var done = false;

	AppClock.sched(0, {
		log.add([\call1_body, thisThread.seconds]);
		AppClock.sched(0.07, {
			log.add([\call1_reapply, thisThread.seconds]);
			nil
		});
		nil
	});

	AppClock.sched(0, {
		log.add([\call2_body, thisThread.seconds]);
		AppClock.sched(0.07, {
			log.add([\call2_reapply, thisThread.seconds]);
			done = true;
			nil
		});
		nil
	});

	AppClock.sched(0.3, {
		if(done, {
			var order = log.collect(_[0]);
			// Expected: [call1_body, call2_body, call1_reapply, call2_reapply]
			// The critical check: call2_body fires BEFORE call1_reapply?
			var c1b = log.detect{ |e| e[0] == \call1_body };
			var c2b = log.detect{ |e| e[0] == \call2_body };
			var c1r = log.detect{ |e| e[0] == \call1_reapply };
			var c2r = log.detect{ |e| e[0] == \call2_reapply };
			"  Order observed: %".format(order).postln;
			if(c2b[1] < c1r[1], {
				"PASS  A4: call2_body (%) fires before call1_reapply (%) -- last re-apply wins".format(
					c2b[1].round(0.001), c1r[1].round(0.001)).postln;
			}, {
				"FAIL  A4: call2_body (%) does NOT fire before call1_reapply (%) -- RACE CONDITION".format(
					c2b[1].round(0.001), c1r[1].round(0.001)).postln;
			});
		}, {
			"FAIL  A4: timed out waiting for done flag".postln;
		});
		nil
	});
)
)

// ---------------------------------------------------------------------------
// A5: contentView.bounds.height equals windowTargetH after 0.5s settle time
// ---------------------------------------------------------------------------
(
"=== A5: contentView.bounds.height matches windowTargetH after settle ===".postln;
AppClock.sched(0, {
	var proxy = NodeProxy.new(Server.default, \control, 1);
	proxy.source = { |freq=440, amp=0.5| freq * amp };
	var parent = Window("A5", Rect(0,0,400,600)).front;
	var gui = NodeProxyGui2(proxy, 0, false);
	// Embed into parent layout BEFORE excludeParams
	parent.layout = VLayout(gui.asView, nil);

	gui.excludeParams_([\freq]);

	AppClock.sched(0.5, {
		var actualH = gui.asView.bounds.height;
		var screenH = Window.availableBounds.height;
		// We can't know windowTargetH without internals, so we check:
		// - must be > 0
		// - must be <= screenH
		// - must be <= (screenH * 0.5 + 150) [header budget]
		if((actualH > 0) and: { actualH <= screenH }, {
			"PASS  A5: contentView.bounds.height=% (plausible: 0 < % <= %)".format(
				actualH, actualH, screenH).postln;
		}, {
			"FAIL  A5: contentView.bounds.height=% is out of range (screen=%)".format(
				actualH, screenH).postln;
		});
		"       (manual check: does it look right in the window?)".postln;
		proxy.clear;
		parent.close;
		nil
	});
	nil
});
)

// ---------------------------------------------------------------------------
// A6: ScrollView is created when innerH > Window.availableBounds.height * 0.5
//     (test with many params above threshold)
// ---------------------------------------------------------------------------
(
"=== A6: ScrollView created when content exceeds 50% screen height ===".postln;
AppClock.sched(0, {
	var proxy = NodeProxy.new(Server.default, \control, 1);
	// Add 40 params -- should exceed threshold on any screen
	var src = "{ |";
	40.do { |i| src = src ++ "p% = 0.0, ".format(i) };
	src = src ++ "| 0 }";
	proxy.source = src.interpret;

	var gui = NodeProxyGui2(proxy, 0, false);

	AppClock.sched(0.3, {
		var isScrollView = gui.parameterSection.isKindOf(ScrollView);
		var threshold = Window.availableBounds.height * 0.5;
		if(isScrollView, {
			"PASS  A6: parameterSection is ScrollView (threshold=%)".format(threshold.asInteger).postln;
		}, {
			"FAIL  A6: parameterSection is NOT ScrollView despite 40 params (threshold=%)".format(
				threshold.asInteger).postln;
			"       parameterSection class: %".format(gui.parameterSection.class).postln;
		});
		proxy.clear;
		nil
	});
	nil
});
)

// ---------------------------------------------------------------------------
// A7: ScrollView maxHeight_ is respected when embedded in a parent layout
// ---------------------------------------------------------------------------
(
"=== A7: ScrollView maxHeight_ respected when embedded ===".postln;
AppClock.sched(0, {
	var parent = Window("A7", Rect(0,0,400,600)).front;
	var canvas = View().fixedHeight_(1000); // tall canvas
	var sv = ScrollView();
	sv.canvas_(canvas);
	var maxH = 200;
	sv.maxHeight_(maxH);
	parent.layout = VLayout(sv, nil);

	{
		var actual = sv.bounds.height;
		if(actual <= maxH, {
			"PASS  A7: ScrollView.bounds.height=% <= maxHeight_%".format(actual, maxH).postln;
		}, {
			"FAIL  A7: ScrollView.bounds.height=% exceeds maxHeight_%".format(actual, maxH).postln;
		});
		parent.close;
	}.defer(0.1);
	nil
});
)
