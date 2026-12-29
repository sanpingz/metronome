import SwiftUI

/// Everything that lives in the pond and only shows itself sometimes.
extension PondScene {
    /// After the rain, behind the hills.
    @ViewBuilder func rainbow(_ L: PondLayout) -> some View {
        if let (_, e) = active(.rain), e > 1.5 {
            let radius = min(size.width * 0.42, size.height * 0.42)
            let band = radius * 0.055
            let colors: [UInt32] = [0xFF6B6B, 0xFF9F1C, 0xFFE14D, 0x5CC94A, 0x3BB8F0, 0x8E7CFF]
            ZStack {
                ForEach(colors.indices, id: \.self) { i in
                    Circle()
                        .trim(from: 0.5, to: 0.5 + 0.5 * min(1, (e - 1.5) / 1.5))
                        .stroke(Color(hex: colors[i]), lineWidth: band + 0.5)
                        .frame(width: (radius - band * CGFloat(i)) * 2, height: (radius - band * CGFloat(i)) * 2)
                }
            }
            .opacity(0.75 * min(1, (9 - e) / 1.5))
            .accessibilityElement()
            .accessibilityLabel("Rainbow")
            .position(x: size.width * 0.45, y: L.waterTop)
        }
    }

    /// Rain, or something nicer, falls from the cloud that was tickled, wherever it drifts.
    @ViewBuilder func rain(_ L: PondLayout) -> some View {
        if let (secret, e) = active(.rain), e < 4 {
            let cloud = PondLayout.cloud(secret.cloud, in: size, at: t, scale: s)
            let treat = secret.find == .rainbow ? nil : secret.find?.emoji
            Canvas { ctx, _ in
                ctx.opacity = min(1, 4 - e)
                for k in 0..<(treat == nil ? 22 : 12) {
                    let fall = (hash01(k, 21) + e * (treat == nil ? 1.6 : 0.6)).truncatingRemainder(dividingBy: 1)
                    let x = cloud.center.x + cloud.width * (hash01(k, 22) - 0.5) * 0.9
                    let top = cloud.center.y + cloud.width * 0.25
                    let y = top + (L.waterTop - top) * fall
                    if let treat {
                        ctx.draw(Text(treat).font(.system(size: 17 * s)), at: CGPoint(x: x + 5 * s * sin(e * 4 + Double(k)), y: y))
                        continue
                    }
                    var drop = Path()
                    drop.move(to: CGPoint(x: x, y: y))
                    drop.addLine(to: CGPoint(x: x, y: y + 9 * s))
                    ctx.stroke(drop, with: .color(Color(hex: 0x3B9BE8).opacity(0.8)),
                               style: StrokeStyle(lineWidth: 3 * s, lineCap: .round))
                }
            }
            .allowsHitTesting(false)
        }
    }

    /// Fish leap up behind the lily pads.
    func fish(_ L: PondLayout) -> some View {
        ForEach(model.secrets) { secret in
            let e = t - secret.time
            if secret.kind == .fish, e < secret.duration {
                let start = point(secret.spot)
                // Always toward the middle, so it never leaps out of the pond.
                let way: CGFloat = secret.spot.x < 0.5 ? 1 : -1
                let q = min(1, max(0, e))
                let end = CGPoint(x: start.x + way * size.width * 0.18, y: start.y)
                ZStack {
                    ripple(at: start, since: e)
                    if secret.find != nil { ripple(at: end, since: e - 1) }
                    if e < 1, let emoji = secret.find?.emoji {
                        Text(emoji)
                            .font(.system(size: 38 * s))
                            .scaleEffect(x: -way, y: 1)
                            .rotationEffect(.degrees(way * (100 * q - 50)))
                            .opacity(min(1, min(q, 1 - q) * 10))
                            .position(x: start.x + (end.x - start.x) * q,
                                      y: start.y - size.height * 0.26 * 4 * q * (1 - q))
                    }
                }
                .accessibilityElement()
                .accessibilityLabel(secret.find?.name ?? "Ripple")
                .accessibilityIdentifier(secret.find == nil ? "Ripple" : "Fish")
            }
        }
    }

    @ViewBuilder private func ripple(at p: CGPoint, since e: Double) -> some View {
        if e > 0, e < 1.2 {
            ForEach(0..<2, id: \.self) { i in
                let grow = max(0, e - Double(i) * 0.2)
                Ellipse()
                    .stroke(.white.opacity(0.8 * (1 - e / 1.2)), lineWidth: 3 * s)
                    .frame(width: (16 + 60 * grow) * s, height: (6 + 22 * grow) * s)
                    .position(p)
            }
        }
    }

    /// The ones that fly in front of everything.
    func flyingSecrets(_ L: PondLayout) -> some View {
        ForEach(model.secrets) { secret in
            let e = t - secret.time
            if e < secret.duration {
                let fade = min(1, (secret.duration - e) / 0.5)
                switch secret.kind {
                case .bug:
                    // Round and round, up and away.
                    let flower = L.flower.center
                    let angle = e * 4
                    let reach = 12 + 16 * e
                    Text(secret.find?.emoji ?? "")
                        .font(.system(size: 28 * s))
                        .scaleEffect(min(1, e * 5))
                        .rotationEffect(.degrees(sin(e * 18) * 8))
                        .opacity(fade)
                        .accessibilityLabel(secret.find?.name ?? "")
                        .accessibilityIdentifier("Bug")
                        .position(x: flower.x + (cos(angle) * reach + e * 22) * s,
                                  y: flower.y + (sin(angle) * reach * 0.6 - e * 34) * s)
                case .dart:
                    Group {
                        if let emoji = secret.find?.emoji {
                            Text(emoji).font(.system(size: 32 * s))
                        } else {
                            DragonflyView(size: 40 * s, t: t)
                        }
                    }
                    .opacity(fade)
                    .accessibilityElement()
                    .accessibilityLabel(secret.find?.name ?? "")
                    .accessibilityIdentifier("From the reeds")
                    .position(dartPoint(secret, at: e))
                case .shootingStar:
                    shootingStar(secret.find, since: e)
                        .accessibilityElement()
                        .accessibilityLabel(secret.find?.name ?? "")
                        .accessibilityIdentifier("From the moon")
                case .fish, .rain, .fireflies:
                    EmptyView()
                }
            }
        }
    }

    /// Dragonflies dart, hover, and dart again, until they are across the pond.
    private func dartPoint(_ secret: PondSecret, at e: Double) -> CGPoint {
        let step = min(4, Int(e))
        func stop(_ i: Int) -> CGPoint {
            guard i > 0 else { return point(secret.spot) }
            let along = Double(i) / 5 * 1.2
            let x = secret.spot.x < 0.5 ? along : 1 - along
            return CGPoint(x: size.width * x, y: size.height * (0.28 + 0.3 * hash01(secret.seed + i, 31)))
        }
        let from = stop(step), to = stop(step + 1)
        let q = min(1, (e - Double(step)) / 0.45)
        let ease = q * q * (3 - 2 * q)
        return CGPoint(x: from.x + (to.x - from.x) * ease, y: from.y + (to.y - from.y) * ease + 3 * s * sin(t * 7))
    }

    private func shootingStar(_ find: Find?, since e: Double) -> some View {
        // A plain star is easier to follow across the sky.
        let emoji = find == Find.moon[0] ? "⭐️" : find?.emoji ?? ""
        return Canvas { ctx, size in
            let from = CGPoint(x: size.width * 0.66, y: size.height * 0.16)
            let to = CGPoint(x: size.width * 0.12, y: size.height * 0.36)
            func along(_ q: Double) -> CGPoint {
                CGPoint(x: from.x + (to.x - from.x) * q, y: from.y + (to.y - from.y) * q)
            }
            let head = min(1, e / 0.9)
            let fade = min(1, max(0, (2 - e) / 1.1))
            // A trail of stardust that lingers after the star is gone.
            for i in 0..<40 {
                let q = Double(i) / 40
                guard q < head else { break }
                let p = along(q)
                let d = (1.5 + 4.5 * q * hash01(i, 41)) * s
                let y = p.y + (hash01(i, 42) - 0.5) * 8 * s + e * 6 * s
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - d / 2, y: y - d / 2, width: d, height: d)),
                         with: .color(Color(hex: 0xFFF6C8).opacity(fade * (0.3 + 0.7 * q))))
            }
            if e < 1.1 {
                ctx.draw(Text(emoji).font(.system(size: 28 * s)), at: along(head))
            }
        }
        .allowsHitTesting(false)
    }

    /// Someone crossing the pond while the beat plays: swimmers behind the pads, flyers over the hills.
    @ViewBuilder func visitor(_ L: PondLayout) -> some View {
        if let visit = model.visit, t - visit.time < Visit.duration {
            let e = t - visit.time
            let q = e / Visit.duration
            let x = size.width * (visit.leftToRight ? -0.12 + 1.24 * q : 1.12 - 1.24 * q)
            Group {
                if visit.visitor.isGoldenFrog {
                    goldenFrog(hop: abs(sin(e * 3.2)))
                        .position(x: x, y: L.waterTop + size.height * 0.01 - size.height * 0.09 * abs(sin(e * 3.2)))
                } else {
                    let y = visit.visitor.flies
                        ? size.height * 0.4 + 12 * s * sin(e * 2.2)
                        : L.waterTop + size.height * 0.03 + 2.5 * s * sin(e * 3)
                    Text(visit.visitor.emoji)
                        .font(.system(size: 40 * s))
                        // Emoji animals look to the left.
                        .scaleEffect(x: visit.leftToRight ? -1 : 1, y: 1)
                        .rotationEffect(.degrees(sin(e * 3) * 5))
                        .overlay(alignment: .top) {
                            if visit.visitor.isFamily {
                                Text("💛")
                                    .font(.system(size: 18 * s))
                                    .scaleEffect(1 + 0.2 * sin(e * 6))
                                    .offset(y: -20 * s)
                            }
                        }
                        .position(x: x, y: y)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(visit.visitor.name)
        }
    }

    private func goldenFrog(hop: Double) -> some View {
        ZStack {
            GoldenFrogView(size: 52 * s, mouthOpen: hop)
            ForEach(0..<4, id: \.self) { i in
                Text("✨")
                    .font(.system(size: 15 * s))
                    .opacity(0.3 + 0.7 * abs(sin(t * 4 + Double(i) * 1.7)))
                    .offset(x: (i.isMultiple(of: 2) ? -1 : 1) * 32 * s, y: (i < 2 ? -20 : 10) * s)
            }
        }
    }

    // MARK: Helpers

    private func point(_ spot: UnitPoint) -> CGPoint {
        CGPoint(x: size.width * spot.x, y: size.height * spot.y)
    }

    /// The latest secret of some kind that is still going, and for how long it has been.
    func active(_ kind: PondSecret.Kind) -> (PondSecret, Double)? {
        guard let secret = model.secrets.last(where: { $0.kind == kind }) else { return nil }
        let e = t - secret.time
        return e >= 0 && e < secret.duration ? (secret, e) : nil
    }
}

struct GoldenFrogView: View {
    let size: CGFloat
    var mouthOpen: Double = 0

    var body: some View {
        FrogView(size: size, mouthOpen: mouthOpen)
            .hueRotation(.degrees(-62))
            .saturation(1.4)
            .brightness(0.12)
    }
}

struct DragonflyView: View {
    let size: CGFloat
    let t: Double

    var body: some View {
        let d = size
        let flap = 0.75 + 0.25 * sin(t * 40)
        ZStack {
            ForEach(0..<4, id: \.self) { i in
                Ellipse().fill(Color(hex: 0xE4F8FF).opacity(0.85))
                    .overlay(Ellipse().stroke(Color(hex: 0x7CC6E8), lineWidth: d * 0.02))
                    .frame(width: d * 0.52, height: d * 0.17)
                    .scaleEffect(y: flap)
                    .offset(x: d * 0.27)
                    .rotationEffect(.degrees([-22, 18, 162, 202][i]))
                    .offset(y: -d * 0.12)
            }
            Capsule().fill(Color(hex: 0x1FA6A0))
                .frame(width: d * 0.1, height: d * 0.72)
                .offset(y: d * 0.12)
            Circle().fill(Color(hex: 0x147C86))
                .frame(width: d * 0.22)
                .offset(y: -d * 0.26)
            HStack(spacing: d * 0.04) {
                Circle().fill(.white).frame(width: d * 0.08)
                Circle().fill(.white).frame(width: d * 0.08)
            }
            .offset(y: -d * 0.28)
        }
        .frame(width: d, height: d)
        .rotationEffect(.degrees(12))
    }
}
