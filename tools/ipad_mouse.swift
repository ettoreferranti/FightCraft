// Mouse support for iPad, which Godot lacks. tools/ipad.sh puts this in the app.
// Raw movement and buttons go to scripts/tablet_mouse.gd over a loopback socket;
// the game sends back "1" or "0" to lock or free the pointer.
import GameController
import ObjectiveC
import UIKit

private let gamePort: UInt16 = 24547
private let bridgePort: UInt16 = 24548

private final class MouseBridge {
	static let shared = MouseBridge()
	var locked = false
	private var fd: Int32 = -1
	private var source: DispatchSourceRead?
	private var buttons = 0

	private func address(_ port: UInt16) -> sockaddr_in {
		var a = sockaddr_in()
		a.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
		a.sin_family = sa_family_t(AF_INET)
		a.sin_port = port.bigEndian
		a.sin_addr.s_addr = inet_addr("127.0.0.1")
		return a
	}

	func start() {
		fd = socket(AF_INET, SOCK_DGRAM, 0)
		var a = address(bridgePort)
		let size = socklen_t(MemoryLayout<sockaddr_in>.size)
		let ok = withUnsafePointer(to: &a) {
			$0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, size) }
		}
		guard ok == 0 else { return }
		let s = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
		s.setEventHandler { [weak self] in self?.receive() }
		s.resume()
		source = s
		NotificationCenter.default.addObserver(forName: .GCMouseDidConnect, object: nil, queue: .main) { [weak self] n in
			if let m = n.object as? GCMouse { self?.attach(m) }
		}
		GCMouse.mice().forEach(attach)
	}

	private func attach(_ mouse: GCMouse) {
		guard let m = mouse.mouseInput else { return }
		m.mouseMovedHandler = { [weak self] _, dx, dy in self?.send(dx, -dy) }
		m.leftButton.pressedChangedHandler = { [weak self] _, _, down in self?.press(1, down) }
		m.scroll.valueChangedHandler = { [weak self] _, x, y in
			let turn = y != 0 ? y : x
			if turn != 0 { self?.send(0, 0, wheel: turn) }
		}
		m.rightButton?.pressedChangedHandler = { [weak self] _, _, down in self?.press(2, down) }
	}

	private func press(_ bit: Int, _ down: Bool) {
		buttons = down ? buttons | bit : buttons & ~bit
		send(0, 0)
	}

	private func send(_ dx: Float, _ dy: Float, wheel: Float? = nil) {
		let data = Array(("\(dx),\(dy),\(buttons)" + (wheel.map { ",\($0)" } ?? "")).utf8)
		var a = address(gamePort)
		_ = withUnsafePointer(to: &a) {
			$0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
				sendto(fd, data, data.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
			}
		}
	}

	private func receive() {
		var buf = [UInt8](repeating: 0, count: 16)
		guard recv(fd, &buf, buf.count, 0) > 0 else { return }
		locked = buf[0] == UInt8(ascii: "1")
		for scene in UIApplication.shared.connectedScenes {
			for window in (scene as? UIWindowScene)?.windows ?? [] {
				guard let root = window.rootViewController else { continue }
				allowLock(type(of: root))
				root.setNeedsUpdateOfPrefersPointerLocked()
			}
		}
	}

	/// Godot's view controller never asks for a locked pointer, so answer for it.
	private func allowLock(_ cls: AnyClass) {
		let answer: @convention(block) (AnyObject) -> Bool = { _ in MouseBridge.shared.locked }
		class_addMethod(cls, #selector(getter: UIViewController.prefersPointerLocked), imp_implementationWithBlock(answer), "B@:")
	}
}

@_cdecl("fightcraft_mouse_start")
public func fightcraftMouseStart() {
	DispatchQueue.main.async { MouseBridge.shared.start() }
}
