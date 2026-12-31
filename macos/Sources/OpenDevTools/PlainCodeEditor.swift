import AppKit
import SwiftUI

private final class MaskAwareTextView: NSTextView {
    var shouldInterceptPasteForMask: (() -> Bool)?
    var onMaskedPaste: ((String, NSTextView) -> Void)?
    var onBlockedKeyPress: (() -> Void)?

    private func handlePasteOrFallback(_ sender: Any?, fallback: () -> Void) {
        let intercept = !isEditable || (shouldInterceptPasteForMask?() ?? false)
        if intercept, let onMaskedPaste,
           let pasted = NSPasteboard.general.string(forType: .string) {
            onMaskedPaste(pasted, self)
            return
        }
        fallback()
    }

    override func paste(_ sender: Any?) {
        handlePasteOrFallback(sender) { super.paste(sender) }
    }

    override func pasteAsPlainText(_ sender: Any?) {
        handlePasteOrFallback(sender) { super.pasteAsPlainText(sender) }
    }

    override func keyDown(with event: NSEvent) {
        if !isEditable {
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if flags.contains(.command) || flags.contains(.control) {
                super.keyDown(with: event)
                return
            }
            onBlockedKeyPress?()
            return
        }
        super.keyDown(with: event)
    }
}

struct PlainCodeEditor: NSViewRepresentable {
    @Binding var text: String
    var fontSize: CGFloat = 12
    var isEditable: Bool = true
    var maskedDisplay: String? = nil
    var isMaskEnabled: Bool = false
    var externalRevision: Int = 0
    var language: SyntaxLanguage = .plain
    var maskedLanguage: SyntaxLanguage = .masked
    var onMaskedEdit: ((String) -> Void)? = nil
    var onBlockedKeyPress: (() -> Void)? = nil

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
        tv.shouldInterceptPasteForMask = { [weak coord = context.coordinator] in
            coord?.parent.isMaskEnabled ?? false
        }
        tv.onMaskedPaste = { [weak coord = context.coordinator] str, textView in
            coord?.handleMaskedPaste(str, textView: textView)
        }
        tv.onBlockedKeyPress = { [weak coord = context.coordinator] in
            coord?.parent.onBlockedKeyPress?()
        }
        tv.minSize = .zero
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)

        let effectiveMasked: String? = text.isEmpty ? nil : maskedDisplay
        let isMaskedMode = (effectiveMasked != nil)
        tv.isEditable = isEditable && (!isMaskedMode || onMaskedEdit != nil)
        tv.isSelectable = true
        tv.drawsBackground = false
        tv.isRichText = false
        tv.allowsUndo = true
        let baseFont = SyntaxHighlighter.monoFont(size: fontSize, weight: .regular)
        let baseColor = isMaskedMode ? NSColor.secondaryLabelColor : NSColor.labelColor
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

        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isContinuousSpellCheckingEnabled = false
        tv.isGrammarCheckingEnabled = false
        tv.isAutomaticLinkDetectionEnabled = false
        tv.isAutomaticDataDetectionEnabled = false
        tv.smartInsertDeleteEnabled = false

        let initial = effectiveMasked ?? text
        let effectiveLang = isMaskedMode ? maskedLanguage : language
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
        context.coordinator.lastWasUnmasked = !isMaskedMode
        context.coordinator.lastLanguage = effectiveLang
        context.coordinator.lastMaskEnabled = isMaskEnabled
        context.coordinator.lastExternalRevision = externalRevision
        scroll.documentView = tv
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let tv = scroll.documentView as? NSTextView else { return }

        let coord = context.coordinator
        let isFocused = (tv.window?.firstResponder === tv)
        if !isFocused {
            coord.isTypingUnmasked = false
            coord.didEditMaskedInCurrentFocus = false
        }

        // External commands (Auto-Fix, Undo, Reset, Preset) always refresh even while focused
        if externalRevision != coord.lastExternalRevision {
            coord.lastExternalRevision = externalRevision
            coord.isTypingUnmasked = false
            coord.didEditMaskedInCurrentFocus = false
        }

        // If Mask Mode was explicitly turned ON (false -> true), immediately mask even if focused
        if isMaskEnabled && !coord.lastMaskEnabled && !text.isEmpty {
            coord.isTypingUnmasked = false
            coord.didEditMaskedInCurrentFocus = false
        }
        coord.lastMaskEnabled = isMaskEnabled

        let effectiveMasked: String?
        if text.isEmpty || (coord.isTypingUnmasked && isFocused) {
            effectiveMasked = nil
        } else {
            effectiveMasked = maskedDisplay
        }

        let isUnmasked = (effectiveMasked == nil)
        let effectiveEditable = isEditable && (isUnmasked || onMaskedEdit != nil)
        if tv.isEditable != effectiveEditable {
            tv.isEditable = effectiveEditable
        }

        let appearanceName = scroll.effectiveAppearance.name
        let effectiveLang = isUnmasked ? language : maskedLanguage
        let desired = effectiveMasked ?? text

        // While user is actively typing inline inside a masked Connection String, don't overwrite from normalized outputs.redacted
        if !isUnmasked && onMaskedEdit != nil && isFocused && coord.didEditMaskedInCurrentFocus {
            if appearanceName == coord.lastAppearanceName && effectiveLang == coord.lastLanguage && !coord.lastWasUnmasked {
                return
            }
        }

        let styleChanged = appearanceName != coord.lastAppearanceName
            || isUnmasked != coord.lastWasUnmasked
            || effectiveLang != coord.lastLanguage
        let textChanged = desired != coord.lastDisplayedText

        guard styleChanged || textChanged else { return }

        let baseFont = SyntaxHighlighter.monoFont(size: fontSize, weight: .regular)
        let baseColor = isUnmasked ? NSColor.labelColor : NSColor.secondaryLabelColor

        if !textChanged {
            coord.lastAppearanceName = appearanceName
            coord.lastWasUnmasked = isUnmasked
            coord.lastLanguage = effectiveLang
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

        // Always abort active IME composition when transitioning into Mask Mode
        if !isUnmasked && (onMaskedEdit == nil || coord.lastWasUnmasked) {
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

        coord.lastDisplayedText = desired
        coord.lastAppearanceName = appearanceName
        coord.lastWasUnmasked = isUnmasked
        coord.lastLanguage = effectiveLang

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
        var isTypingUnmasked: Bool = false
        var didEditMaskedInCurrentFocus: Bool = false
        var lastMaskEnabled: Bool = false
        var lastExternalRevision: Int = 0
        private var isHighlighting: Bool = false

        init(_ parent: PlainCodeEditor) { self.parent = parent }

        private static func looksLikeFullConnStr(_ s: String) -> Bool {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.contains("://") { return true }
            let low = trimmed.lowercased()
            let prefixes = [
                "server=", "data source=", "host=", "jdbc:",
                "psql ", "mongosh ", "redis-cli ", "mysqlsh ", "export "
            ]
            return prefixes.contains(where: { low.hasPrefix($0) })
        }

        @MainActor
        func handleMaskedPaste(_ pasted: String, textView: NSTextView) {
            guard parent.isEditable else { return }
            if let onMaskedEdit = parent.onMaskedEdit,
               !lastWasUnmasked,
               !textView.string.isEmpty {
                let nsText = textView.string as NSString
                let sel = textView.selectedRange()
                if sel.length < nsText.length && !Self.looksLikeFullConnStr(pasted) {
                    let spliced = nsText.replacingCharacters(in: sel, with: pasted)
                    textView.string = spliced
                    let newLoc = sel.location + (pasted as NSString).length
                    textView.setSelectedRange(NSRange(location: newLoc, length: 0))
                    if let storage = textView.textStorage {
                        isHighlighting = true
                        let baseFont = SyntaxHighlighter.monoFont(size: parent.fontSize, weight: .regular)
                        SyntaxHighlighter.apply(
                            to: storage,
                            text: spliced,
                            language: parent.maskedLanguage,
                            fontSize: parent.fontSize,
                            baseColor: .secondaryLabelColor
                        )
                        textView.typingAttributes = [.font: baseFont, .foregroundColor: NSColor.secondaryLabelColor]
                        isHighlighting = false
                    }
                    lastDisplayedText = spliced
                    didEditMaskedInCurrentFocus = true
                    onMaskedEdit(spliced)
                    return
                }
            }
            isTypingUnmasked = false
            didEditMaskedInCurrentFocus = false
            if parent.text != pasted {
                parent.text = pasted
            }
        }

        func textDidBeginEditing(_ notification: Notification) {
            if lastWasUnmasked {
                isTypingUnmasked = true
            }
        }

        func textDidEndEditing(_ notification: Notification) {
            isTypingUnmasked = false
            didEditMaskedInCurrentFocus = false
            guard let tv = notification.object as? NSTextView else { return }
            if !parent.text.isEmpty, let masked = parent.maskedDisplay {
                let baseFont = SyntaxHighlighter.monoFont(size: parent.fontSize, weight: .regular)
                tv.isEditable = parent.isEditable && (parent.onMaskedEdit != nil)
                if masked != tv.string {
                    tv.string = masked
                }
                if let storage = tv.textStorage {
                    SyntaxHighlighter.apply(
                        to: storage,
                        text: masked,
                        language: parent.maskedLanguage,
                        fontSize: parent.fontSize,
                        baseColor: .secondaryLabelColor
                    )
                }
                tv.typingAttributes = [.font: baseFont, .foregroundColor: NSColor.secondaryLabelColor]
                tv.undoManager?.removeAllActions()
                lastDisplayedText = masked
                lastWasUnmasked = false
                lastLanguage = parent.maskedLanguage
            }
        }

        func textDidChange(_ notification: Notification) {
            guard !isHighlighting else { return }
            guard let tv = notification.object as? NSTextView else { return }
            let current = tv.string
            lastDisplayedText = current

            if !lastWasUnmasked, let onMaskedEdit = parent.onMaskedEdit {
                didEditMaskedInCurrentFocus = true
                if !tv.hasMarkedText(), let storage = tv.textStorage {
                    isHighlighting = true
                    let baseFont = SyntaxHighlighter.monoFont(size: parent.fontSize, weight: .regular)
                    SyntaxHighlighter.apply(
                        to: storage,
                        text: current,
                        language: parent.maskedLanguage,
                        fontSize: parent.fontSize,
                        baseColor: .secondaryLabelColor
                    )
                    tv.typingAttributes = [.font: baseFont, .foregroundColor: NSColor.secondaryLabelColor]
                    isHighlighting = false
                }
                onMaskedEdit(current)
                return
            }

            guard lastWasUnmasked || isTypingUnmasked else { return }
            isTypingUnmasked = true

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
    var isMaskEnabled: Bool = false
    var externalRevision: Int = 0
    var language: SyntaxLanguage = .plain
    var maskedLanguage: SyntaxLanguage = .masked
    var onMaskedEdit: ((String) -> Void)? = nil
    var onBlockedKeyPress: (() -> Void)? = nil
    var trailingPadding: CGFloat = 0

    var body: some View {
        PlainCodeEditor(
            text: $text,
            fontSize: fontSize,
            isEditable: isEditable,
            maskedDisplay: maskedDisplay,
            isMaskEnabled: isMaskEnabled,
            externalRevision: externalRevision,
            language: language,
            maskedLanguage: maskedLanguage,
            onMaskedEdit: onMaskedEdit,
            onBlockedKeyPress: onBlockedKeyPress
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
