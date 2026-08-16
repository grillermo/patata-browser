import AppKit
import ApplicationServices

private extension CGEventType {
    // Core Graphics does not import kCGEventSystemDefined as an enum member.
    static let systemDefined = CGEventType(
        rawValue: UInt32(NSEvent.EventType.systemDefined.rawValue)
    )!
}

enum EventTapError: Error {
    case permissionDenied
}

@MainActor
final class EventTap {
    private let isFrontmost: () -> Bool
    private let onQuit: () -> Void
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    init(isFrontmost: @escaping () -> Bool, onQuit: @escaping () -> Void) {
        self.isFrontmost = isFrontmost
        self.onQuit = onQuit
    }

    func start() throws {
        let eventsOfInterest = [
            CGEventType.keyDown,
            .keyUp,
            .flagsChanged,
            .systemDefined,
        ].reduce(CGEventMask(0)) { mask, type in
            mask | (CGEventMask(1) << type.rawValue)
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventsOfInterest,
            callback: EventTap.callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            throw EventTapError.permissionDenied
        }

        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CGEvent.tapEnable(tap: tap, enable: false)
            throw EventTapError.permissionDenied
        }

        self.tap = tap
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    func stop() {
        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        source = nil
        tap = nil
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        guard isFrontmost() else { return Unmanaged.passUnretained(event) }
        if type == .flagsChanged { return nil }

        let input: KeyInput
        if type == .systemDefined {
            guard let auxiliaryInput = Self.auxiliaryInput(from: event) else { return nil }
            input = auxiliaryInput
        } else {
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            input = .keyboard(keyCode: keyCode, modifiers: Self.modifiers(from: event.flags))
        }

        switch KeyPolicy.decision(for: input) {
        case .passThrough:
            return Unmanaged.passUnretained(event)
        case .swallow:
            return nil
        case .quit:
            if type == .keyDown { onQuit() }
            return nil
        }
    }

    static func auxiliaryInput(from event: CGEvent) -> KeyInput? {
        guard let data1 = NSEvent(cgEvent: event)?.data1 else { return nil }
        return .auxiliary(keyType: (data1 & 0xffff_0000) >> 16)
    }

    private static func modifiers(from flags: CGEventFlags) -> KeyModifiers {
        var modifiers: KeyModifiers = []
        if flags.contains(.maskCommand) { modifiers.insert(.command) }
        if flags.contains(.maskAlternate) { modifiers.insert(.option) }
        if flags.contains(.maskControl) { modifiers.insert(.control) }
        if flags.contains(.maskShift) { modifiers.insert(.shift) }
        if flags.contains(.maskSecondaryFn) { modifiers.insert(.function) }
        if flags.contains(.maskAlphaShift) { modifiers.insert(.capsLock) }
        return modifiers
    }

    private nonisolated static let callback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else { return Unmanaged.passUnretained(event) }
        let owner = Unmanaged<EventTap>.fromOpaque(userInfo).takeUnretainedValue()
        // CGEvent is non-Sendable; carry only its unretained address through the
        // synchronous main-actor assertion.
        let eventAddress = UInt(bitPattern: Unmanaged.passUnretained(event).toOpaque())
        let resultAddress: UInt? = MainActor.assumeIsolated {
            guard let eventPointer = UnsafeRawPointer(bitPattern: eventAddress) else { return nil }
            let isolatedEvent = Unmanaged<CGEvent>
                .fromOpaque(eventPointer)
                .takeUnretainedValue()
            return owner.handle(type: type, event: isolatedEvent).map {
                UInt(bitPattern: $0.toOpaque())
            }
        }
        guard let resultAddress, let resultPointer = UnsafeRawPointer(bitPattern: resultAddress) else {
            return nil
        }
        return Unmanaged<CGEvent>.fromOpaque(resultPointer)
    }
}
