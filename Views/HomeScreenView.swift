import SwiftUI
import EventKit

// MARK: - Apple Design System

private enum AppleUI {
    // ── Typography ──
    static let title = Font.system(size: 15, weight: .semibold, design: .rounded)
    static let subtitle = Font.system(size: 13, weight: .medium, design: .rounded)
    static let time = Font.system(size: 12, weight: .medium, design: .rounded)
    static let caption = Font.system(size: 11, weight: .regular, design: .rounded)
    static let mini = Font.system(size: 9, weight: .bold, design: .rounded)

    // ── Colors ──
    static let primaryText = Color.white.opacity(0.9)
    static let secondaryText = Color.white.opacity(0.6)
    static let dimText = Color.white.opacity(0.4)
    
    // Glass Pill Styles
    static let pillBg = Color.white.opacity(0.08)
    static let pillBorder = Color.white.opacity(0.05)
    static let activePillBg = Color.white.opacity(0.15)
}

// MARK: - Home Screen

struct HomeScreenView: View {
    @ObservedObject private var appState = AppState.shared
    @ObservedObject private var manager = NowPlayingManager.shared

    var body: some View {
        HStack(spacing: 16) {
            // ── Player ──
            GlassPlayerPanel()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // ── Right column: Calendar strip ──
            GlassCalendarStrip()
                .frame(width: 250)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Player Panel (Liquid Glass)

private struct GlassPlayerPanel: View {
    @ObservedObject private var manager = NowPlayingManager.shared

    var body: some View {
        HStack(spacing: 16) {
            if manager.title.isEmpty {
                emptyState
            } else {
                playerContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var artAccent: Color {
        if let nsColor = manager.albumArtColor {
            return Color(nsColor: nsColor)
        }
        return Color.white
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "waveform")
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(AppleUI.dimText)
            Text("No Media Playing")
                .font(AppleUI.caption)
                .foregroundStyle(AppleUI.dimText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var playerContent: some View {
        HStack(alignment: .top, spacing: 14) {
            // ── Album Art ──
            AlbumArtView(image: manager.albumArt, size: 110, cornerRadius: 20)
                .shadow(color: .black.opacity(0.3), radius: 10, y: 5)

            // ── Track Info + Controls ──
            VStack(alignment: .leading, spacing: 2) {
                // Constrained content exactly matching Album Art height
                VStack(alignment: .leading, spacing: 0) {
                    // Track info
                    VStack(alignment: .leading, spacing: 2) {
                        MarqueeText(
                            text: manager.title,
                            font: .custom("Sixta-Bold", size: 16),
                            color: .white,
                            speed: 24
                        )
                        .frame(height: 24)
                        .id(manager.title)
                        .transition(.push(from: .bottom))

                        if !manager.artist.isEmpty {
                            Text(manager.artist)
                                .font(.custom("Sixta-Medium", size: 14))
                                .foregroundStyle(Color.white.opacity(0.6))
                                .lineLimit(1)
                        }
                    }
                    
                    Spacer()
                    
                    // ── Transport Controls ──
                    HStack(spacing: 16) {
                        AppleMusicSkipButton(isForward: false, iconSize: 14) {
                            manager.previousTrack()
                        }
                        
                        Button(action: { manager.togglePlayPause() }) {
                            Image(systemName: manager.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(Color.white)
                                .contentTransition(.symbolEffect(.replace))
                                .animation(.easeInOut(duration: 0.08), value: manager.isPlaying)
                        }
                        .buttonStyle(.plain)
                        
                        AppleMusicSkipButton(isForward: true, iconSize: 14) {
                            manager.nextTrack()
                        }
                    }
                    // Fix applied: explicitly centering horizontally in bounds
                    .frame(maxWidth: .infinity, alignment: .center)
                    
                    Spacer()
                    
                    // ── Progress Bar (Apple Principles scrubbing) ──
                    ProgressBar(
                        progress: manager.progress,
                        trackHeight: 4,
                        knobSize: 12
                    ) { newProgress in
                        manager.seek(to: manager.duration * newProgress)
                    }
                }
                .frame(height: 110) // Lock bounded block exclusively to Album height
                
                // ── Timestamps (Pushed visually outside the album art baseline bounds) ──
                HStack {
                    Text(formatTime(manager.elapsedTime))
                        .font(.custom("Sixta-Regular", size: 11))
                        .foregroundStyle(Color.white.opacity(0.6))
                    
                    Spacer()
                    
                    Text("-" + formatTime(max(0, manager.duration - manager.elapsedTime)))
                        .font(.custom("Sixta-Regular", size: 11))
                        .foregroundStyle(Color.white.opacity(0.6))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func formatTime(_ time: TimeInterval) -> String {
        guard time > 0 && time.isFinite else { return "00:00" }
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private var secondaryLine: String {
        let artist = sanitized(manager.artist)
        let album = sanitized(manager.album)
        if let artist, let album { return "\(artist) · \(album)" }
        return artist ?? album ?? manager.sourceName
    }

    private func sanitized(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

// MARK: - Transport Button Style

/// A button style that provides a satisfying bounce-scale animation on press,
/// replicating the feel of native Apple media controls.
struct TransportButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.78 : 1.0)
            .opacity(configuration.isPressed ? 0.6 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.55, blendDuration: 0), value: configuration.isPressed)
    }
}

// MARK: - Glass Button

private struct GlassButton: View {
    let icon: String
    var size: CGFloat = 20
    var isPrimary: Bool = false
    let action: () -> Void

    @State private var isHovering = false
    @State private var isPressed = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(isPrimary ? .black : (isHovering ? .white : AppleUI.primaryText))
                .frame(width: isPrimary ? 44 : 36, height: isPrimary ? 44 : 36)
                .background(
                    Circle()
                        .fill(isPrimary ? Color.white : (isHovering ? AppleUI.activePillBg : Color.clear))
                )
                .scaleEffect(isPressed ? 0.88 : 1.0)
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isPressed)
                .animation(.easeOut(duration: 0.15), value: isHovering)
        }
        .buttonStyle(.plain)
        .hoverPointer()
        .onHover { isHovering = $0 }
        .onLongPressGesture(minimumDuration: .infinity, pressing: { p in isPressed = p }, perform: {})
    }
}

// MARK: - Calendar Week Strip (Liquid Glass)

private struct GlassCalendarStrip: View {
    @ObservedObject private var manager = CalendarManager.shared
    @ObservedObject private var weatherManager = WeatherManager.shared
    @ObservedObject private var appState = AppState.shared

    @State private var selectedDate: Date
    @State private var centerDate: Date
    @State private var scrollTarget: Int? = nil

    private let calendar = Foundation.Calendar.current
    private let today: Date
    private static let halfRange = 365
    private static let todayIndex = halfRange
    private let dayCount: Int

    init() {
        let cal = Foundation.Calendar.current
        let t = cal.startOfDay(for: Date())
        self.today = t
        self._selectedDate = State(initialValue: t)
        self._centerDate = State(initialValue: t)
        self.dayCount = Self.halfRange * 2 + 1
    }

    private func date(at index: Int) -> Date {
        calendar.date(byAdding: .day, value: index - Self.halfRange, to: today)!
    }

    private func index(for date: Date) -> Int {
        let days = calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: date)).day ?? 0
        return max(0, min(dayCount - 1, Self.halfRange + days))
    }

    var body: some View {
        VStack(spacing: 8) {
            // ── Top Row: Month & Weather ──
            HStack {
                HStack(spacing: 8) {
                    Button {
                        let target = calendar.date(byAdding: .month, value: -1, to: selectedDate) ?? selectedDate
                        selectedDate = calendar.startOfDay(for: target)
                        scrollTarget = index(for: target)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppleUI.dimText)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Text(monthAbbreviation.uppercased())
                        .font(.custom("Sixta-Bold", size: 16))
                        .foregroundStyle(AppleUI.primaryText)

                    Button {
                        let target = calendar.date(byAdding: .month, value: 1, to: selectedDate) ?? selectedDate
                        selectedDate = calendar.startOfDay(for: target)
                        scrollTarget = index(for: target)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppleUI.dimText)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if !isCurrentWeek {
                        Button {
                            selectedDate = calendar.startOfDay(for: Date())
                            scrollTarget = Self.todayIndex
                        } label: {
                            Image(systemName: "arrow.uturn.backward.circle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(Color.white.opacity(0.8))
                        }
                        .buttonStyle(.plain)
                        .transition(.scale.combined(with: .opacity))
                    }
                }

                Spacer()
                weatherBadge
            }
            .padding(.horizontal, 4)

            // ── Scrollable date strip ──
            GeometryReader { containerGeo in
                let cellWidth = containerGeo.size.width / 7
                let containerMidX = containerGeo.frame(in: .global).midX
                let halfStrip = containerGeo.size.width / 2

                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 0) {
                            ForEach(0..<dayCount, id: \.self) { idx in
                                let d = date(at: idx)
                                GeometryReader { cellGeo in
                                    let cellMidX = cellGeo.frame(in: .global).midX
                                    let dist = abs(cellMidX - containerMidX)
                                    let norm = min(dist / halfStrip, 1.0)
                                    let scale = 1.0 - norm * 0.4
                                    let alpha = 1.0 - norm * 0.7

                                    dayCell(d)
                                        .scaleEffect(scale)
                                        .opacity(alpha)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                        .preference(key: CenterDatePreferenceKey.self,
                                                    value: CenterDateEntry(date: d, distance: dist))
                                }
                                .frame(width: cellWidth, height: 58)
                                .id(idx)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .onPreferenceChange(CenterDatePreferenceKey.self) { entry in
                        if let entry {
                            centerDate = entry.date
                            // Sync selection to the snapped center date so events update
                            if !calendar.isDate(selectedDate, inSameDayAs: entry.date) {
                                selectedDate = entry.date
                            }
                        }
                    }
                    .onHover { hovering in
                        appState.disableTabSwipe = hovering
                    }
                    .onAppear {
                        DispatchQueue.main.async {
                            proxy.scrollTo(Self.todayIndex, anchor: .center)
                        }
                    }
                    .onChange(of: scrollTarget) { _, target in
                        guard let target else { return }
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                            proxy.scrollTo(target, anchor: .center)
                        }
                        scrollTarget = nil
                    }
                }
            }
            .frame(height: 58)

            // ── Events ──
            eventsSummary
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { manager.selectDate(selectedDate) }
        .onChange(of: selectedDate) { _, d in manager.selectDate(d) }
        .onDisappear { appState.disableTabSwipe = false }
    }

    private var isCurrentWeek: Bool {
        calendar.isDate(selectedDate, equalTo: Date(), toGranularity: .weekOfYear)
    }

    // ── Day Cell ──
    @ViewBuilder
    private func dayCell(_ d: Date) -> some View {
        let isToday = calendar.isDateInToday(d)
        let isSelected = calendar.isDate(d, inSameDayAs: selectedDate)
        let dayNum = calendar.component(.day, from: d)
        let weekday = calendar.component(.weekday, from: d)
        let label = String(Self.shortWeekdaySymbols[weekday - 1].prefix(1))

        Button {
            let tapped = calendar.startOfDay(for: d)
            selectedDate = tapped
            scrollTarget = index(for: tapped)
        } label: {
            VStack(spacing: 4) {
                Text(label)
                    .font(AppleUI.mini)
                    .foregroundStyle(isToday || isSelected ? .white : AppleUI.dimText)

                ZStack {
                    if isToday {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 26, height: 26)
                    }
                    Text("\(dayNum)")
                        .font(.custom("Sixta-Medium", size: 14))
                        .foregroundStyle(isToday ? .black : isSelected ? .white : AppleUI.primaryText)
                }
                .frame(width: 26, height: 26)

                if manager.hasEvents(on: d) {
                    Circle()
                        .fill(isToday ? Color.white : isSelected ? .white.opacity(0.8) : AppleUI.secondaryText)
                        .frame(width: 4, height: 4)
                } else {
                    Color.clear.frame(width: 4, height: 4)
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected && !isToday ? AppleUI.activePillBg : isToday ? AppleUI.pillBg : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    // ── Weather ──
    @ViewBuilder
    private var weatherBadge: some View {
        if appState.weatherEnabled {
            HStack(spacing: 8) {
                switch appState.weatherPrimaryMetric {
                case .temperature:
                    HStack(spacing: 6) {
                        conditionIcon
                        formattedTempView(weatherManager.weather.temperature)
                    }
                case .aqi:
                    weatherDetailValue(icon: "aqi.medium", value: "\(weatherManager.weather.aqi)")
                case .wind:
                    weatherDetailValue(icon: "wind", value: "\(Int(weatherManager.weather.windSpeed))mph")
                case .humidity:
                    weatherDetailValue(icon: "humidity.fill", value: "\(weatherManager.weather.humidity)%")
                case .uv:
                    weatherDetailValue(icon: "sun.max.fill", value: "UV \(Int(weatherManager.weather.uvIndex))")
                case .feelsLike:
                    HStack(spacing: 6) {
                        conditionIcon
                        formattedTempView(weatherManager.weather.feelsLike, prefix: "Feels ")
                    }
                case .highLow:
                    HStack(spacing: 6) {
                        conditionIcon
                        HStack(spacing: 4) {
                            Text("H:\(Int(weatherManager.weather.temperatureHigh.rounded()))°")
                            Text("L:\(Int(weatherManager.weather.temperatureLow.rounded()))°")
                        }
                        .font(.custom("Sixta-Medium", size: 11))
                        .foregroundStyle(AppleUI.primaryText)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(AppleUI.pillBg))
            .overlay(Capsule().stroke(AppleUI.pillBorder, lineWidth: 1))
        }
    }

    private var conditionIcon: some View {
        Image(systemName: weatherManager.weather.conditionIcon.isEmpty ? "cloud.sun.fill" : weatherManager.weather.conditionIcon)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color.white)
    }

    private func weatherDetailValue(icon: String, value: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10))
                .foregroundStyle(AppleUI.dimText)
            Text(value)
                .font(.custom("Sixta-Medium", size: 13))
                .foregroundStyle(AppleUI.primaryText)
        }
    }

    private func formattedTempView(_ temp: Double, prefix: String = "") -> some View {
        let value: Int
        let unit: String
        switch appState.temperatureUnit {
        case .celsius:
            value = Int(temp.rounded())
            unit = "C"
        case .fahrenheit:
            value = Int((temp * 9 / 5 + 32).rounded())
            unit = "F"
        }

        return HStack(spacing: 0) {
            if !prefix.isEmpty {
                Text(prefix)
                    .font(.custom("Sixta-Medium", size: 11))
                    .foregroundStyle(AppleUI.secondaryText)
            }
            Text("\(value)°")
                .font(.custom("Sixta-Medium", size: 13))
            Text(unit)
                .font(.custom("Sixta-Medium", size: 9))
                .baselineOffset(2)
        }
        .foregroundStyle(AppleUI.primaryText)
    }

    // ── Events Summary ──
    @ViewBuilder
    private var eventsSummary: some View {
        let upcoming = upcomingEvents
        if upcoming.isEmpty {
            HStack(spacing: 6) {
                Image(systemName: "calendar")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppleUI.dimText)
                Text(calendar.isDateInToday(selectedDate) ? "No upcoming events" : "No events")
                    .font(AppleUI.caption)
                    .foregroundStyle(AppleUI.dimText)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 4)
        } else {
            let first = upcoming[0]
            let extraCount = upcoming.count - 1

            Button {
                openEventInCalendar(first)
            } label: {
                HStack(spacing: 8) {
                    Capsule()
                        .fill(Color(cgColor: first.calendar.cgColor))
                        .frame(width: 3, height: 16)
                    Text(first.title ?? "Event")
                        .font(AppleUI.subtitle)
                        .foregroundStyle(AppleUI.primaryText)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if extraCount > 0 {
                        Text("\(upcoming.count)")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.7))
                            .frame(width: 16, height: 16)
                            .background(Circle().fill(Color.white.opacity(0.12)))
                    }
                    Text(Self.timeFormatter.string(from: first.startDate))
                        .font(AppleUI.time)
                        .foregroundStyle(AppleUI.secondaryText)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AppleUI.pillBg)
                )
            }
            .buttonStyle(.plain)
        }
    }

    private func openEventInCalendar(_ event: EKEvent) {
        if let id = event.eventIdentifier,
           let url = URL(string: "ical://ekevent/\(id)?method=show&options=more") {
            NSWorkspace.shared.open(url)
        } else {
            NSWorkspace.shared.open(URL(string: "x-apple-calevent://")!)
        }
    }

    // ── Data ──
    private var upcomingEvents: [EKEvent] {
        if calendar.isDateInToday(selectedDate) {
            return manager.todayEvents.filter { $0.endDate > Date() }
        } else {
            return manager.selectedDateEvents
        }
    }

    private var monthAbbreviation: String {
        Self.monthFormatter.string(from: centerDate)
    }

    fileprivate static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM"
        return f
    }()

    fileprivate static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }()

    fileprivate static let fullWeekdaySymbols = Foundation.Calendar.current.shortWeekdaySymbols
    fileprivate static let shortWeekdaySymbols = Foundation.Calendar.current.veryShortWeekdaySymbols
}

// MARK: - Center Date Tracking

private struct CenterDateEntry: Equatable {
    let date: Date
    let distance: CGFloat
}

private struct CenterDatePreferenceKey: PreferenceKey {
    static var defaultValue: CenterDateEntry? = nil

    static func reduce(value: inout CenterDateEntry?, nextValue: () -> CenterDateEntry?) {
        guard let next = nextValue() else { return }
        if let current = value {
            if next.distance < current.distance {
                value = next
            }
        } else {
            value = next
        }
    }
}
