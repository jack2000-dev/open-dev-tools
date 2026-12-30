import AppKit
import SwiftUI

private final class MaskAwareTextView: NSTextView {
    var onMaskedPaste: ((String) -> Void)?

    override func paste(_ sender: Any?) {
        if !isEditable, let onMaskedPaste,
           let pasted = NSPasteboard.general.string(forType: .string) {
            onMaskedPaste(pasted)
            return
        }
        super.paste(sender)
    }
}

struct PlainCodeEditor: NSViewRepresentable {
    @Binding var text: String
    var fontSize: CGFloat = 12
    var isEditable: Bool = true
    var maskedDisplay: String? = nil
    var language: SyntaxLanguage = .plain
    var maskedLanguage: SyntaxLanguage = .masked
    var showBorder: Bool = false
    var cornerRadius: CGFloat = 0
    var trailingPadding: CGFloat = 0

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSScrollView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 300, height: proposal.height ?? 100)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder

        let tv = MaskAwareTextView(frame: .zero)
        tv.delegate = context.coordinator
        tv.onMaskedPaste = { [weak coord = context.coordinator] str in
            coord?.handleMaskedPaste(str)
        }
        tv.minSize = .zero
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        tv.isEditable = isEditable && maskedDisplay == nil
        tv.isSelectable = true
        tv.drawsBackground = false
        tv.isRichText = false
        tv.allowsUndo = true
        let baseFont = SyntaxHighlighter.monoFont(size: fontSize, weight: .regular)
        let baseColor = maskedDisplay == nil ? NSColor.labelColor : NSColor.secondaryLabelColor
        tv.font = baseFont
        tv.textColor = baseColor
        tv.insertionPointColor = NSColor.labelColor
        tv.textContainerInset = NSSize(width: 10, height: 10)
        tv.textContainer?.lineFragmentPadding = 0
        tv.textContainer?.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        tv.textContainer?.widthTracksTextView = true
        tv.layoutManager?.allowsNonContiguousLayout = true
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]

        // Disable macOS smart substitutions, spellcheck & link/data detectors
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isContinuousSpellCheckingEnabled = false
        tv.isGrammarCheckingEnabled = false
        tv.isAutomaticLinkDetectionEnabled = false
        tv.isAutomaticDataDetectionEnabled = false
        tv.smartInsertDeleteEnabled = false

        let initial = maskedDisplay ?? text
        let effectiveLang = (maskedDisplay == nil) ? language : maskedLanguage
        tv.string = initial
        if let storage = tv.textStorage {
            SyntaxHighlighter.apply(
                to: storage,
                text: initial,
                language: effectiveLang,
                fontSize: fontSize,
                baseColor: baseColor
            )
        }
        tv.typingAttributes = [.font: baseFont, .foregroundColor: baseColor]

        context.coordinator.lastDisplayedText = initial
        context.coordinator.lastAppearanceName = scroll.effectiveAppearance.name
        context.coordinator.lastWasUnmasked = (maskedDisplay == nil)
        context.coordinator.lastLanguage = effectiveLang
        scroll.documentView = tv
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let tv = scroll.documentView as? NSTextView else { return }

        let effectiveEditable = isEditable && maskedDisplay == nil
        if tv.isEditable != effectiveEditable {
            tv.isEditable = effectiveEditable
        }

        let appearanceName = scroll.effectiveAppearance.name
        let isUnmasked = (maskedDisplay == nil)
        let effectiveLang = isUnmasked ? language : maskedLanguage
        let desired = maskedDisplay ?? text

        let styleChanged = appearanceName != context.coordinator.lastAppearanceName
            || isUnmasked != context.coordinator.lastWasUnmasked
            || effectiveLang != context.coordinator.lastLanguage
        let textChanged = desired != context.coordinator.lastDisplayedText

        // O(1) fast-path skip during sidebar animations & unrelated redraws
        guard styleChanged || textChanged else { return }

        let baseFont = SyntaxHighlighter.monoFont(size: fontSize, weight: .regular)
        let baseColor = isUnmasked ? NSColor.labelColor : NSColor.secondaryLabelColor

        if !textChanged {
            context.coordinator.lastAppearanceName = appearanceName
            context.coordinator.lastWasUnmasked = isUnmasked
            context.coordinator.lastLanguage = effectiveLang
            tv.insertionPointColor = NSColor.labelColor
            if !tv.hasMarkedText(), let storage = tv.textStorage {
                SyntaxHighlighter.apply(
                    to: storage,
                    text: desired,
                    language: effectiveLang,
                    fontSize: fontSize,
                    baseColor: baseColor
                )
            }
            tv.typingAttributes = [.font: baseFont, .foregroundColor: baseColor]
            return
        }

        if !isUnmasked {
            // Never let active IME composition leak secrets when Mask Mode turns on
            if tv.hasMarkedText() { tv.unmarkText() }
        } else if tv.hasMarkedText() {
            return
        }

        let oldRanges = tv.selectedRanges
        tv.string = desired
        if let storage = tv.textStorage {
            SyntaxHighlighter.apply(
                to: storage,
                text: desired,
                language: effectiveLang,
                fontSize: fontSize,
                baseColor: baseColor
            )
        }
        tv.typingAttributes = [.font: baseFont, .foregroundColor: baseColor]
        tv.insertionPointColor = NSColor.labelColor
        tv.undoManager?.removeAllActions()

        context.coordinator.lastDisplayedText = desired
        context.coordinator.lastAppearanceName = appearanceName
        context.coordinator.lastWasUnmasked = isUnmasked
        context.coordinator.lastLanguage = effectiveLang

        // Clamp selection ranges safely to avoid NSRangeException when text shrinks
        let maxLen = (desired as NSString).length
        let clamped: [NSValue] = oldRanges.map { val in
            let r = val.rangeValue
            let loc = min(r.location, maxLen)
            let len = min(r.length, max(0, maxLen - loc))
            return NSValue(range: NSRange(location: loc, length: len))
        }
        tv.selectedRanges = clamped
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: PlainCodeEditor
        var lastDisplayedText: String = ""
        var lastAppearanceName: NSAppearance.Name? = nil
        var lastWasUnmasked: Bool = true
        var lastLanguage: SyntaxLanguage = .plain
        private var isHighlighting: Bool = false

        init(_ parent: PlainCodeEditor) { self.parent = parent }

        func handleMaskedPaste(_ pasted: String) {
            guard parent.isEditable else { return }
            if parent.text != pasted {
                parent.text = pasted
            }
        }

        func textDidChange(_ notification: Notification) {
            guard !isHighlighting, parent.maskedDisplay == nil else { return }
            guard let tv = notification.object as? NSTextView else { return }
            let current = tv.string
            lastDisplayedText = current

            // Preserve IME composition underline/candidates until committed
            if !tv.hasMarkedText(), let storage = tv.textStorage {
                isHighlighting = true
                let baseFont = SyntaxHighlighter.monoFont(size: parent.fontSize, weight: .regular)
                SyntaxHighlighter.apply(
                    to: storage,
                    text: current,
                    language: parent.language,
                    fontSize: parent.fontSize,
                    baseColor: .labelColor
                )
                tv.typingAttributes = [.font: baseFont, .foregroundColor: NSColor.labelColor]
                isHighlighting = false
            }

            if parent.text != current {
                parent.text = current
            }
        }
    }
}

struct CodeEditorCard: View {
    @Binding var text: String
    var fontSize: CGFloat = 12
    var isEditable: Bool = true
    var maskedDisplay: String? = nil
    var language: SyntaxLanguage = .plain
    var maskedLanguage: SyntaxLanguage = .masked
    var trailingPadding: CGFloat = 0

    var body: some View {
        PlainCodeEditor(
            text: $text,
            fontSize: fontSize,
            isEditable: isEditable,
            maskedDisplay: maskedDisplay,
            language: language,
            maskedLanguage: maskedLanguage,
            trailingPadding: trailingPadding
        )
        .padding(.vertical, 2)
        .padding(.leading, 2)
        .padding(.trailing, 2 + trailingPadding)
        .background(
            Color(nsColor: .textBackgroundColor),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
        )
    }
}

final class PrivacyHostView: NSView {
    private var configured = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard !configured, let window else { return }
        configured = true
        window.isRestorable = false
        window.toolbarStyle = .unified
    }
}

struct WindowPrivacyAccessor: NSViewRepresentable {
    func makeNSView(context: Context) -> PrivacyHostView {
        PrivacyHostView(frame: .zero)
    }

    func updateNSView(_ nsView: PrivacyHostView, context: Context) {
        // Intentionally empty — configured once in viewDidMoveToWindow() for zero sidebar lag
    }
}
