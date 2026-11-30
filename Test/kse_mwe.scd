// =====================================================================
// Minimal Working Example: KSE GUI hierarchy
// =====================================================================
// Replicates the nested gui2 view structure of the Klong Sound
// Environment (KSE) without audio, channels, harmony, OSC, or any
// other engine logic. Purpose: visually compare slider-height
// behaviour between `main` and `feature/fix-slider-height-growth`.
//
// Hierarchy mirrored from KlongSoundEnvironmentGui.sc + KlongGenGui.sc:
//   Window
//     VLayout
//       ScrollView (fixedHeight 350, no vertical scroller)
//         canvas: View
//           HLayout (1px margins)            <- hosts gui2 views
//             gui2 view A (3 params)
//             gui2 view B (8 params)
//             gui2 view C (15 params)
//             gui2 view D (15 params)
//             <nil spacer>
//       secondRow (HLayout, fixedHeight 26)  <- placeholder buttons
//       thirdRow  (HLayout, fixedHeight 21)  <- placeholder StaticText
//
// Run order:
//   1. Boot server          (s.boot)
//   2. Evaluate Block 1     (build Ndefs)
//   3. Evaluate Block 2     (build window + nested gui2 views)
//   4. Resize the window vertically and watch slider heights
//   5. Cmd+. to clean up
//
// Try on both branches:
//   - main:                              sliders grow with window
//   - feature/fix-slider-height-growth:  sliders stay at sliderHeight
// =====================================================================


// --------- Block 1 : Ndefs with varying parameter counts -------------
(
// View A : 3 params -- minimal section, exercises small-content layout
Ndef(\one, {
	|p1 = 0.5|
});

// View B : 8 params -- medium section, typical mediator size
Ndef(\two, {
	|p1 = 0.5, p2 = 0.5, p3 = 0.5, medium = 0.5,
	 longParamterName = 0.5, p6 = 0.5, p7 = 0.5, p8 = 0.5|
	Silent.ar(2) * [p1, p2, p3, p6, p7, p8].sum;
});

// View C : 15 params -- large section, exercises scroll-area trigger
Ndef(\three, {
	|these = 0.5, are = 0.5, all = 0.5, paramters = 0.5, with = 0.5,
	 different = 0.5, character = 0.5, count = 0.5, and = 0.5, result = 0.5,
	 in = 0.5, ugly = 0.5, spacings = 0.5, p14 = 0.5, p15 = 0.5|
});

// View C : 15 params -- large section, exercises scroll-area trigger
Ndef(\four, {
	|these = 0.5, are = 0.5, all = 0.5, paramters = 0.5, with = 0.5,
	 different = 0.5, character = 0.5, count = 0.5, and = 0.5, result = 0.5,
	 in = 0.5, ugly = 0.5, spacings = 0.5, p14 = 0.5, p15 = 0.5|
});


// Register specs so sliders have ranges to draw from.
// (Not strictly required -- gui2 falls back to defaults -- but matches KSE.)
Spec.add(\p1,  [0, 1]); Spec.add(\p2,  [0, 1]); Spec.add(\p3,  [0, 1]);
Spec.add(\p4,  [0, 1]); Spec.add(\p5,  [0, 1]); Spec.add(\p6,  [0, 1]);
Spec.add(\p7,  [0, 1]); Spec.add(\p8,  [0, 1]);
Spec.add(\medium, [0, 1]); Spec.add(\p02, [0, 1]); Spec.add(\p03, [0, 1]);
Spec.add(\longParameterName, [0, 1]); Spec.add(\p05, [0, 1]); Spec.add(\p06, [0, 1]);
Spec.add(\p07, [0, 1]); Spec.add(\p08, [0, 1]); Spec.add(\p09, [0, 1]);
Spec.add(\p10, [0, 1]); Spec.add(\p11, [0, 1]); Spec.add(\p12, [0, 1]);
Spec.add(\p13, [0, 1]); Spec.add(\p14, [0, 1]); Spec.add(\p15, [0, 1]);



// --------- Block 2 : Window + nested gui2 hierarchy ------------------

// Set to true to cap every gui2 parameter section at ~paramViewHeight
// (matches the KSE deferred max-height pattern). Views with fewer params
// stay at their natural size; taller ones scroll internally. Leave false
// to let the views fill the scroll-row freely -- which is what exposes
// the slider-growth bug.
~pinParamViewHeight = true;
~paramViewHeight    = 150;

~mweWindow.notNil.if { ~mweWindow.close };

~mweWindow = Window("KSE MWE -- slider-height test",
	Rect(100, 100, 1200, 420)
).front;
~mweWindow.layout = VLayout();

// --- firstRow : horizontal ScrollView hosting gui2 views ------------
//  Mirrors KlongGenGui.sc:13-36 -- a ScrollView whose canvas is an
//  inner View with an HLayout. Both viewport and canvas are pinned
//  to the same height so the row never grows vertically.
~scrollHeight = 350;
~scrollView = ScrollView(nil, [0, 0, 100, 100]);
~scrollContainer = View(nil);
~scrollContainer.layout = HLayout();
~scrollContainer.layout.margins_([1, 1, 1, 1]);
~scrollView.canvas = ~scrollContainer;
~scrollView.hasVerticalScroller_(false);
~scrollView.fixedHeight_(~scrollHeight);
~scrollContainer.maxHeight_(~scrollHeight);
~mweWindow.layout.add(~scrollView);

// --- secondRow / thirdRow : placeholders for visual fidelity --------
~secondRow = View(nil, [0, 0, 100, 500]);
~secondRow.layout = HLayout();
~secondRow.layout.margins_([1, 1, 1, 1]);
~mweWindow.layout.add(~secondRow);

~thirdRow = View(nil, [0, 0, 100, 500]);
~thirdRow.layout = HLayout();
~thirdRow.layout.margins_([1, 1, 1, 1]);
~mweWindow.layout.add(~thirdRow);

// --- helper : matches prMakeConfiguredGui2 from KSE -----------------
~makeConfiguredGui2 = { |ndefKey|
	var view = Ndef(ndefKey).gui2(0, false, false);
	view.font_(Font.monospace(12));
	view.sliderHeight_(30);
	view.transportButtonMinWidth_(20);
	view.numberBoxWidth_(50);
	view.labelWidth_(75);
	view
};

// --- create the gui2 views and add to the scroll container ---------
~viewSmall  = ~makeConfiguredGui2.(\one);
~viewMedium = ~makeConfiguredGui2.(\two);
~viewLarge  = ~makeConfiguredGui2.(\three);
~viewFour   = ~makeConfiguredGui2.(\four);

// Optional max height -- cap each gui2 parameter section if the flag is set.
// Views smaller than ~paramViewHeight stay at their natural size; taller ones scroll.
if(~pinParamViewHeight) {
	[~viewSmall, ~viewMedium, ~viewLarge, ~viewFour].do { |v|
		v.paramSectionMaxHeight_(~paramViewHeight);
	};
};


// Exclude params to vary visible count further (mirrors KSE pattern,
// where macroView hides \intOff, \varOff, \freq, \amp etc.).
~viewSmall.excludeParams_([\amp]);          // 3 -> 2 visible
~viewSmall.contentView.layout.add(nil);    // nil spacer inside gui2 contentView

~viewMedium.excludeParams_([\p7, \p8]);     // 8 -> 6 visible
~viewMedium.contentView.layout.add(nil);   // nil spacer inside gui2 contentView

~viewLarge.contentView.layout.add(nil);    // nil spacer inside gui2 contentView

~viewFour.contentView.layout.add(nil);     // nil spacer inside gui2 contentView

~scrollContainer.layout.add(~viewSmall);
~scrollContainer.layout.add(~viewMedium);
~scrollContainer.layout.add(~viewLarge);
~scrollContainer.layout.add(~viewFour);


~scrollContainer.layout.add(nil);  // trailing spacer (matches KSE)

// --- placeholder content for secondRow / thirdRow -------------------


~thirdRow.layout.add(StaticText(nil).string_("from: cm").font_(Font("Monaco", 15)));
~thirdRow.layout.add(StaticText(nil).string_("morph: 0.0").font_(Font("Monaco", 15)));
~thirdRow.layout.add(StaticText(nil).string_("to: ab").font_(Font("Monaco", 15)));

// Fixed heights for the non-gui2 rows -- matches KSE.
~secondRow.fixedHeight_(26);
~thirdRow.fixedHeight_(21);


~mweWindow.onClose = {
	~viewSmall  = nil;
	~viewMedium = nil;
	~viewLarge  = nil;
	~viewFour   = nil;
	~scrollContainer = nil;
	~scrollView = nil;
};
)


// --------- Cleanup ---------------------------------------------------
(
~mweWindow.notNil.if { ~mweWindow.close };
Ndef(\one).clear;
Ndef(\two).clear;
Ndef(\three).clear;
Ndef(\four).clear;
)
