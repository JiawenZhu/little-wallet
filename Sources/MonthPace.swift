import SwiftUI
import Charts

/// How a month's spending builds up day by day, next to the month before.
struct MonthPace: Equatable {
    struct Point: Identifiable, Equatable {
        var day: Int
        var total: Double
        var id: Int { day }
    }

    /// Running total through each day; the current month stops at today.
    var current: [Point]
    var previous: [Point]
    var daysInMonth: Int
    /// How many days of the month are counted so far.
    var through: Int
    var isCurrentMonth: Bool

    var total: Double { current.last?.total ?? 0 }
    /// The month before, up to the same day; the whole of it once the month is over.
    var previousSoFar: Double {
        isCurrentMonth ? previous.last { $0.day <= through }?.total ?? 0 : previous.last?.total ?? 0
    }

    init(payments: [Payment], month: Date, now: Date = .now, calendar: Calendar = .current) {
        let start = calendar.dateInterval(of: .month, for: month)?.start ?? month
        let before = calendar.date(byAdding: .month, value: -1, to: start) ?? start
        isCurrentMonth = calendar.isDate(start, equalTo: now, toGranularity: .month)
        daysInMonth = calendar.range(of: .day, in: .month, for: start)?.count ?? 30
        through = isCurrentMonth ? calendar.component(.day, from: now) : daysInMonth
        current = Self.running(payments, month: start, through: through, calendar: calendar)
        previous = Self.running(payments, month: before, through: calendar.range(of: .day, in: .month, for: before)?.count ?? 30, calendar: calendar)
    }

    private static func running(_ payments: [Payment], month: Date, through: Int, calendar: Calendar) -> [Point] {
        var byDay: [Int: Double] = [:]
        for tx in payments where calendar.isDate(tx.date, equalTo: month, toGranularity: .month) {
            // A payment dated later than today still counts in the month's total.
            byDay[min(calendar.component(.day, from: tx.date), through), default: 0] += tx.spent
        }
        var sum = 0.0
        return (1...max(1, through)).map { day in
            sum += byDay[day] ?? 0
            return Point(day: day, total: sum)
        }
    }

    /// "$42 less than this time last month"
    func comparison(lastName: String) -> String? {
        guard previous.last.map({ $0.total > 0 }) == true else { return nil }
        let change = total - previousSoFar
        let when = isCurrentMonth ? "this time in \(lastName)" : lastName
        if abs(change) < 1 { return "About the same as \(when)" }
        return "\(abs(change).formatted(.currency(code: "USD").precision(.fractionLength(0)))) \(change > 0 ? "more" : "less") than \(when)"
    }
}

/// The month's total, and what fills it: a line in Classic, a tank in Aquarium, lanterns in Night Market. In each, hold and slide to read any day.
struct MonthHero: View {
    let pace: MonthPace
    let month: Date
    let pickMonth: () -> Void
    let shift: (Int) -> Void
    /// The month's own payments, for the lanterns.
    var payments: [Payment] = []
    @EnvironmentObject private var router: AppRouter
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var scheme
    @State private var touched: Int?
    @State private var treat: Treat?
    @AppStorage("scene-treat-given") private var knowsTreat = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var name: String { month.formatted(.dateTime.month(.wide)) }
    private var lastName: String {
        (Calendar.current.date(byAdding: .month, value: -1, to: month) ?? month).formatted(.dateTime.month(.wide))
    }
    private var monthTitle: String {
        Calendar.current.isDate(month, equalTo: .now, toGranularity: .year) ? name : month.formatted(.dateTime.month(.wide).year())
    }
    private var day: Int? { touched.map { min(max(1, $0), pace.daysInMonth) } }
    private var shown: Double {
        guard let day else { return pace.total }
        return pace.current.last { $0.day <= day }?.total ?? 0
    }
    private var hasLast: Bool { (pace.previous.last?.total ?? 0) > 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 2) {
                    Button(action: pickMonth) {
                        HStack(spacing: 5) {
                            Text("Spent in \(monthTitle)")
                            Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                        }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                        .frame(minHeight: 36).contentShape(Rectangle())
                    }
                    .accessibilityLabel("\(monthTitle). Pick a month").accessibilityIdentifier("pick-month")
                    Spacer()
                    arrow("chevron.left", "Previous month") { shift(-1) }
                    arrow("chevron.right", "Next month") { shift(1) }
                        .disabled(pace.isCurrentMonth).opacity(pace.isCurrentMonth ? 0.35 : 1)
                }
                .buttonStyle(.plain)
                Text(dollars(shown)).font(Theme.number(46)).monospacedDigit().foregroundStyle(.white)
                    .contentTransition(reduceMotion ? .identity : .numericText()).lineLimit(1).minimumScaleFactor(0.55)
                    .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: shown)
                    .accessibilityIdentifier("month-total")
                caption.font(.subheadline).foregroundStyle(.white.opacity(0.82)).lineLimit(typeSize.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.8)
            }
            .contentShape(Rectangle())
            // A sideways swipe on the total turns the month.
            .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { drag in
                guard abs(drag.translation.width) > abs(drag.translation.height) * 1.5 else { return }
                let by = drag.translation.width > 0 ? -1 : 1
                if by < 0 || !pace.isCurrentMonth { shift(by) }
            })
            if pace.total > 0 || hasLast { if Theme.style.isScenic { scene } else { chart } }
        }
        .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 16)
        .background { cardColour }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay {
            if Theme.style.isScenic {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.12), .white.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5)
                    .allowsHitTesting(false)
            }
        }
        .shadow(color: .black.opacity(0.18), radius: 18, y: 10)
    }

    private var caption: Text {
        if let day {
            let last = pace.previous.last { $0.day <= day }?.total ?? 0
            return Text(day > pace.through ? "\(lastName) \(day): \(dollars(last))" : "Through \(name) \(day)\(hasLast ? " · \(lastName): \(dollars(last))" : "")")
        }
        return Text(pace.comparison(lastName: lastName) ?? (pace.total > 0 ? "\(dollars(pace.total / Double(max(1, pace.through)))) a day on average" : "Nothing spent yet"))
    }

    private func arrow(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                .frame(width: 40, height: 40).contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    // MARK: - Living scenes

    /// The tank is one piece of glass, so its card is the colour of the air inside, lit from the top.
    @ViewBuilder
    private var cardColour: some View {
        if Theme.style == .aquarium {
            TankScene.airColor(night: scheme == .dark)
                .overlay(alignment: .top) { LinearGradient(colors: [.white.opacity(0.12), .clear], startPoint: .top, endPoint: .bottom).frame(height: 130) }
        } else { Rectangle().fill(Theme.hero) }
    }

    private var running: Bool { router.shows(.home) && phase == .active }
    private var finger: Double? { day.map { Double($0 - 1) / Double(max(1, pace.daysInMonth - 1)) } }

    private var scene: some View {
        VStack(spacing: 8) {
            ZStack {
                if Theme.style == .aquarium { tank } else { lanterns }
                scrubber
            }
            .frame(height: 216)
            .padding(.horizontal, -20)
            dayTicks
            if !knowsTreat, !reduceMotion {
                Text(Theme.style == .aquarium ? "Double-tap to feed the fish. Hold to see a day." : "Double-tap to release a lantern. Hold to see a day.")
                    .font(.caption).foregroundStyle(.white.opacity(0.85)).frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).transition(.opacity)
            }
        }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: treat)
        #if DEBUG
        .task {
            // `-demo-treat` double-taps by itself, for screenshots and films.
            guard ProcessInfo.processInfo.arguments.contains("-demo-treat") else { return }
            for x in [0.7, 0.25, 0.5] {
                try? await Task.sleep(for: .seconds(4))
                give(x: x, y: 0.55)
            }
        }
        #endif
    }

    private var tank: some View {
        let last = pace.previous.last?.total ?? 0
        let fill = TankLevel.fill(spent: shown, lastMonth: last)
        return SceneCanvas(running: running) { TankScene(size: $0) } update: { [finger, treat] scene in
            scene.fill = fill
            scene.finger = finger
            scene.treat = treat
        }
        .overlay {
            // The mark on the glass: all of last month.
            if hasLast {
                GeometryReader { geo in
                    let y = geo.size.height * (1 - TankLevel.line)
                    Path { path in path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: geo.size.width, y: y)) }
                        .stroke(.white.opacity(0.85), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [2, 6]))
                    Text("All of \(lastName): \(dollars(last))").font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(.white)
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 8).padding(.vertical, 4).background(Color(hex: "#052B3D").opacity(0.78), in: Capsule())
                        .frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 12)
                        .offset(y: y - 11)
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
        }
        .accessibilityHidden(true)
    }

    /// What each lantern stands for, up to the day under your finger. They keep their places while you slide.
    private var lamps: [(category: SpendCategory, spent: Double)] {
        let whole = payments.reduce(into: [SpendCategory: Double]()) { $0[$1.category, default: 0] += $1.spent }
        let top = whole.filter { $0.value > 0 }.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.rawValue < $1.key.rawValue }.prefix(5).map(\.key)
        guard let day else { return top.map { ($0, whole[$0] ?? 0) } }
        let soFar = payments.filter { min(Calendar.current.component(.day, from: $0.date), pace.through) <= day }
            .reduce(into: [SpendCategory: Double]()) { $0[$1.category, default: 0] += $1.spent }
        return top.map { ($0, max(0, soFar[$0] ?? 0)) }
    }

    private var lanterns: some View {
        let lamps = lamps
        let most = max(0.01, payments.reduce(into: [SpendCategory: Double]()) { $0[$1.category, default: 0] += $1.spent }.values.max() ?? 0)
        return SceneCanvas(running: running) { LanternScene(size: $0) } update: { [finger, treat] scene in
            scene.treat = treat
            scene.lamps = lamps.map { LanternScene.Lamp(category: $0.category, icon: $0.category.info.icon, share: min(1, $0.spent / most)) }
            scene.finger = finger
        }
        .overlay(alignment: .bottom) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(lamps, id: \.category) { lamp in
                    VStack(spacing: 1) {
                        Text(lamp.category.short).font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.9))
                        Text(lamp.spent.formatted(.currency(code: "USD").precision(.fractionLength(0)))).font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(.white)
                    }
                    .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity).padding(.horizontal, 2)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .padding(.top, 34).padding(.bottom, 8)
            .background(LinearGradient(colors: [.clear, Color(hex: "#1B0F20").opacity(0.88)], startPoint: .top, endPoint: .center))
        }
        .accessibilityHidden(true)
    }

    /// Hold and slide to read a day; double-tap for a treat. Neither gets in the way of scrolling.
    private var scrubber: some View {
        GeometryReader { geo in
            // The days start and end where their numbers do, in from the glass.
            let inset: CGFloat = 20, wide = max(1, geo.size.width - inset * 2)
            ZStack(alignment: .topLeading) {
                if let finger {
                    Rectangle().fill(.white.opacity(0.7)).frame(width: 1.5, height: geo.size.height).offset(x: inset + wide * finger - 0.75)
                }
                SceneTouches { x in
                    touched = x.map { 1 + Int((min(1, max(0, ($0 - inset) / wide)) * Double(pace.daysInMonth - 1)).rounded()) }
                } doubleTap: { at in
                    give(x: at.x / max(1, geo.size.width), y: 1 - at.y / max(1, geo.size.height))
                }
            }
        }
        .accessibilityElement()
        .accessibilityAction(named: Theme.style == .aquarium ? "Feed the fish" : "Release a lantern") { give(x: 0.5, y: 0.6) }
        .accessibilityLabel(Theme.style == .aquarium ? "Tank filled with your spending in \(name)" : "Lanterns for your spending in \(name)")
        .accessibilityValue("\(dollars(pace.total)). \(pace.comparison(lastName: lastName) ?? "")")
    }

    private func give(x: Double, y: Double) {
        guard !reduceMotion else { return }
        treat = Treat(count: (treat?.count ?? 0) + 1, x: x, y: y)
        if !knowsTreat { withAnimation(.easeOut(duration: 0.4)) { knowsTreat = true } }
    }

    /// Drawn by hand so each number sits exactly under its day.
    private var dayTicks: some View {
        GeometryReader { geo in
            ForEach([1, 8, 15, 22, pace.daysInMonth], id: \.self) { day in
                let at = Double(day - 1) / Double(pace.daysInMonth - 1)
                Text("\(day)").font(.caption2).foregroundStyle(.white.opacity(0.7)).fixedSize()
                    .position(x: min(max(5, geo.size.width * at), geo.size.width - 7), y: 7)
            }
        }
        .frame(height: 14).dynamicTypeSize(...DynamicTypeSize.large).accessibilityHidden(true)
    }

    // MARK: - Classic

    private var chart: some View {
        VStack(spacing: 8) {
            Chart {
                if hasLast {
                    ForEach(pace.previous) { point in
                        LineMark(x: .value("Day", point.day), y: .value("Spent", point.total), series: .value("Month", "last"))
                            .foregroundStyle(.white.opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1, 5]))
                            .interpolationMethod(.monotone)
                    }
                }
                ForEach(pace.current) { point in
                    AreaMark(x: .value("Day", point.day), y: .value("Spent", point.total), series: .value("Month", "this"))
                        .foregroundStyle(LinearGradient(colors: [Self.line.opacity(0.28), Self.line.opacity(0)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Day", point.day), y: .value("Spent", point.total), series: .value("Month", "this"))
                        .foregroundStyle(Self.line).lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.monotone)
                }
                if let day {
                    RuleMark(x: .value("Day", day)).foregroundStyle(.white.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1))
                }
                if let end = day.flatMap({ day in pace.current.first { $0.day == day } }) ?? (day == nil ? pace.current.last : nil) {
                    PointMark(x: .value("Day", end.day), y: .value("Spent", end.total))
                        .symbol { Circle().fill(Self.line).frame(width: 10, height: 10).overlay(Circle().stroke(Color(hex: "#24493A"), lineWidth: 2)) }
                }
            }
            .chartXScale(domain: 1...pace.daysInMonth)
            .chartYAxis(.hidden)
            .chartXAxis(.hidden)
            .chartXSelection(value: $touched)
            .frame(height: 112)
            .accessibilityElement()
            .accessibilityLabel("Spending in \(name), day by day")
            .accessibilityValue("\(dollars(pace.total)). \(pace.comparison(lastName: lastName) ?? "")")
            dayTicks
            if hasLast {
                HStack(spacing: 16) {
                    HStack(spacing: 6) { Capsule().fill(Self.line).frame(width: 14, height: 3); Text(name) }
                    HStack(spacing: 6) {
                        HStack(spacing: 3) { ForEach(0..<3) { _ in Circle().fill(.white.opacity(0.6)).frame(width: 3, height: 3) } }
                        Text(lastName)
                    }
                    Spacer()
                }
                .font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.82))
                .dynamicTypeSize(...DynamicTypeSize.xxLarge).accessibilityHidden(true)
            }
        }
    }

    private static let line = Color(hex: "#F6B795")
}
