import SwiftUI
import SwiftData

/// 设置页面
struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ThemeManager.self) private var themeManager
    
    var body: some View {
        NavigationStack {
            List {
                // 外观设置
                Section {
                    NavigationLink {
                        ThemeSettingsView()
                    } label: {
                        SettingRow(
                            icon: themeManager.currentTheme.icon,
                            iconColor: Color.accentPrimary,
                            title: Copy.text("profile.theme"),
                            subtitle: themeManager.currentTheme.localizedName
                        )
                    }
                    .buttonStyle(.plain)
                } header: {
                    Text(Copy.text("prefs.appearance"))
                }
                
                // 数据与隐私
                Section {
                    NavigationLink {
                        LocationSettingsView()
                    } label: {
                        SettingRow(
                            icon: "location.fill",
                            iconColor: .blue,
                            title: Copy.text("prefs.location"),
                            subtitle: Copy.text("prefs.conditions")
                        )
                    }
                    .buttonStyle(.plain)
                    
                    NavigationLink {
                        CloudSyncSettingsView()
                    } label: {
                        SettingRow(
                            icon: "icloud.fill",
                            iconColor: .cyan,
                            title: Copy.text("premium.sync"),
                            subtitle: Copy.text("prefs.multiple")
                        )
                    }
                    .buttonStyle(.plain)
                    
                    NavigationLink {
                        HealthDataSettingsView()
                    } label: {
                        SettingRow(
                            icon: "heart.fill",
                            iconColor: .pink,
                            title: Copy.text("profile.health"),
                            subtitle: Copy.text("prefs.cycle")
                        )
                    }
                    .buttonStyle(.plain)
                } header: {
                    Text(Copy.text("profile.privacy"))
                } footer: {
                    Text(Copy.text("prefs.storage"))
                }
                
                // 功能设置
                Section {
                    NavigationLink {
                        LabelManagementView()
                    } label: {
                        SettingRow(
                            icon: "tag.fill",
                            iconColor: Color.accentPrimary,
                            title: Copy.text("profile.manage"),
                            subtitle: Copy.text("prefs.customLabels")
                        )
                    }
                    .buttonStyle(.plain)
                    
                    NavigationLink {
                        FeatureSettingsView()
                    } label: {
                        SettingRow(
                            icon: "slider.horizontal.3",
                            iconColor: .purple,
                            title: Copy.text("prefs.personal"),
                            subtitle: Copy.text("prefs.personalHint")
                        )
                    }
                    .buttonStyle(.plain)
                } header: {
                    Text(Copy.text("prefs.features"))
                }
                
                // 关于
                Section {
                    NavigationLink {
                        AboutView()
                    } label: {
                        SettingRow(
                            icon: "info.circle.fill",
                            iconColor: .gray,
                            title: Copy.text("prefs.aboutApp"),
                            subtitle: Copy.text("prefs.help")
                        )
                    }
                    .buttonStyle(.plain)
                } header: {
                    Text(Copy.text("prefs.about"))
                }
            }
            .navigationTitle(Copy.text("prefs.settings"))
        }
    }
}

// MARK: - 设置行组件

struct SettingRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String?
    
    init(icon: String, iconColor: Color, title: String, subtitle: String? = nil) {
        self.icon = icon
        self.iconColor = iconColor
        self.title = title
        self.subtitle = subtitle
    }
    
    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(iconColor)
                .frame(width: 28)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundColor(AppColors.textPrimary)
                
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(AppColors.textTertiary)
                }
            }
            
            Spacer()
        }
    }
}

// MARK: - 位置服务设置

struct LocationSettingsView: View {
    @State private var weatherManager = WeatherManager()
    
    var body: some View {
        List {
            Section {
                InfoCard {
                    VStack(alignment: .leading, spacing: AppSpacing.small) {
                        Text(Copy.text("prefs.location"))
                            .font(.headline)
                            .foregroundColor(Color.accentPrimary)
                        Text(Copy.text("prefs.locationInfo"))
                            .font(.body)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Section(Copy.text("prefs.uses")) {
                Label(Copy.text("prefs.weather"), systemImage: "cloud.sun.fill")
                Label(Copy.text("prefs.pressure"), systemImage: "gauge.high")
                Label(Copy.text("prefs.humidity"), systemImage: "thermometer.medium")
            }
            
            Section {
                Link(destination: URL(string: UIApplication.openSettingsURLString)!) {
                    Label(Copy.text("prefs.system"), systemImage: "gear")
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationTitle(Copy.text("prefs.location"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - CloudKit同步设置

struct CloudSyncSettingsView: View {
    /// 使用单例，避免多个实例重复注册通知观察者
    private var cloudKitManager: CloudKitManager { CloudKitManager.shared }
    @State private var syncSettingsManager = SyncSettingsManager.shared
    @State private var showRestartAlert = false
    
    var body: some View {
        List {
            // 同步开关
            Section {
                Toggle(isOn: $syncSettingsManager.isSyncEnabled) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.text("prefs.enable"))
                            .font(.body)
                        Text(Copy.text("prefs.local"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .tint(Color.accentPrimary)
            } footer: {
                Text(Copy.text("prefs.restart"))
                    .font(.caption)
                    .foregroundColor(.orange)
            }
            
            // 同步状态卡片
            Section {
                HStack(spacing: AppSpacing.medium) {
                    Image(systemName: cloudKitManager.syncStatus.icon)
                        .font(.title2)
                        .foregroundStyle(cloudKitManager.syncStatus.color)
                        .frame(width: 44, height: 44)
                        .background(cloudKitManager.syncStatus.color.opacity(0.15))
                        .cornerRadius(AppSpacing.cornerRadiusSmall)
                        .symbolEffect(.pulse, isActive: cloudKitManager.syncStatus == .syncing)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(cloudKitManager.syncStatus.displayText)
                            .font(.headline)
                        
                        syncStatusSubtitle
                    }
                    
                    Spacer()
                }
                .padding(.vertical, AppSpacing.small)
                .animation(.easeInOut(duration: 0.3), value: cloudKitManager.syncStatus)
            }
            
            // 最后同步时间（仅在同步已启用时显示）
            if SyncSettingsManager.isSyncCurrentlyEnabled() {
                Section {
                    HStack {
                        Label(Copy.text("prefs.last"), systemImage: "clock.arrow.circlepath")
                            .foregroundColor(.secondary)
                        Spacer()
                        if let lastSync = cloudKitManager.lastSyncDate {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(lastSync.syncRelativeString)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(lastSync.syncAbsoluteString)
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                        } else {
                            Text(Copy.text("prefs.waiting"))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            
            // 同步功能说明
            Section {
                InfoCard {
                    VStack(alignment: .leading, spacing: AppSpacing.small) {
                        Text(Copy.text("prefs.cloud"))
                            .font(.headline)
                            .foregroundColor(Color.accentPrimary)
                        Text(Copy.text("prefs.syncInfo"))
                            .font(.body)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Section(Copy.text("prefs.syncHelp")) {
                Label(Copy.text("prefs.auto"), systemImage: "icloud.fill")
                Label(Copy.text("prefs.private"), systemImage: "lock.shield.fill")
                Label(Copy.text("prefs.privateStorage"), systemImage: "externaldrive.fill.badge.person.crop")
                Label(Copy.text("prefs.offline"), systemImage: "wifi.slash")
            }
            
            Section(Copy.text("prefs.privacy")) {
                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    Text(Copy.text("prefs.privateNote"))
                        .font(.caption)
                    Text(Copy.text("prefs.account"))
                        .font(.caption)
                    Text(Copy.text("prefs.sharing"))
                        .font(.caption)
                    Text(Copy.text("prefs.checkFile"))
                        .font(.caption)
                }
                .foregroundColor(.secondary)
            }
            
            // 同步日志
            if SyncSettingsManager.isSyncCurrentlyEnabled() {
                Section {
                    if cloudKitManager.syncLogs.isEmpty {
                        HStack {
                            Spacer()
                            VStack(spacing: 8) {
                                Image(systemName: "doc.text.magnifyingglass")
                                    .font(.title2)
                                    .foregroundStyle(.tertiary)
                                Text(Copy.text("prefs.empty"))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, AppSpacing.medium)
                            Spacer()
                        }
                    } else {
                        ForEach(cloudKitManager.syncLogs) { entry in
                            SyncLogRow(entry: entry)
                        }
                    }
                } header: {
                    HStack {
                        Text(Copy.text("prefs.log"))
                        Spacer()
                        if !cloudKitManager.syncLogs.isEmpty {
                            Button(Copy.text("prefs.clear")) {
                                withAnimation {
                                    cloudKitManager.clearSyncLogs()
                                }
                            }
                            .font(.caption)
                            .foregroundColor(.red)
                            .textCase(nil)
                        }
                    }
                }
            }
            
            // 操作按钮
            if !cloudKitManager.isICloudAvailable {
                Section {
                    Button {
                        openSystemSettings()
                    } label: {
                        HStack {
                            Image(systemName: "gear")
                            Text(Copy.text("prefs.system"))
                        }
                    }
                }
            }
        }
        .navigationTitle(Copy.text("prefs.cloud"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            cloudKitManager.checkICloudStatus()
        }
        .refreshable {
            cloudKitManager.checkICloudStatus()
        }
        .onChange(of: syncSettingsManager.isSyncEnabled) { oldValue, newValue in
            if oldValue != newValue {
                showRestartAlert = true
                // 更新同步状态显示
                cloudKitManager.checkICloudStatus()
            }
        }
        .alert(Copy.text("prefs.mustRestart"), isPresented: $showRestartAlert) {
            Button(Copy.text("prefs.later"), role: .cancel) { }
            Button(Copy.text("prefs.now")) {
                // 退出应用，用户需要手动重启
                exit(0)
            }
        } message: {
            Text(Copy.text("prefs.restartBody"))
        }
    }
    
    // MARK: - 同步状态副标题
    
    @ViewBuilder
    private var syncStatusSubtitle: some View {
        if cloudKitManager.syncStatus == .disabled {
            Text(Copy.text("prefs.localOnly"))
                .font(.caption)
                .foregroundColor(.secondary)
        } else if cloudKitManager.syncStatus == .syncFailed {
            Text(cloudKitManager.errorMessage ?? Copy.text("prefs.retry"))
                .font(.caption)
                .foregroundColor(.red)
                .lineLimit(2)
        } else if cloudKitManager.syncStatus == .syncing {
            Text(Copy.text("prefs.syncing"))
                .font(.caption)
                .foregroundColor(.blue)
        } else if cloudKitManager.syncStatus == .notSignedIn {
            Text(Copy.text("prefs.signIn"))
                .font(.caption)
                .foregroundColor(.orange)
        } else if cloudKitManager.isICloudAvailable {
            if let lastSync = cloudKitManager.lastSyncDate {
                Text("\(Copy.text("prefs.last")) · \(lastSync.syncRelativeString)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                Text(Copy.text("prefs.ready"))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        } else {
            Text(Copy.text("prefs.checking"))
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
    
    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - 同步日志行组件

struct SyncLogRow: View {
    let entry: SyncLogEntry
    
    var body: some View {
        HStack(spacing: AppSpacing.small) {
            Image(systemName: entry.type.icon)
                .font(.body)
                .foregroundStyle(entry.succeeded ? entry.type.color : .red)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(entry.type.displayText)
                        .font(.subheadline.weight(.medium))
                    
                    if !entry.succeeded {
                        Text(Copy.text("prefs.failed"))
                            .font(.caption2.weight(.medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(.red))
                    }
                }
                
                if let details = entry.details {
                    Text(details)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                
                if let error = entry.errorMessage {
                    Text(error)
                        .font(.caption2)
                        .foregroundColor(.red)
                        .lineLimit(1)
                }
            }
            
            Spacer()
            
            Text(entry.timestamp, format: .dateTime.hour().minute().second())
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - 功能设置

struct FeatureSettingsView: View {
    @Query private var profiles: [UserProfile]
    
    private var userProfile: UserProfile? {
        profiles.first
    }
    
    @State private var premiumManager = PremiumManager.shared
    @State private var enableTCMFeatures = true
    @State private var enableWeatherTracking = true
    @State private var painScoreStyle: PainScoreStyle = .vas
    @State private var showSubscription = false
    
    var body: some View {
        List {
            Section(Copy.text("prefs.toggle")) {
                Toggle(isOn: $enableTCMFeatures) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.text("prefs.tcm"))
                            .font(.body)
                        Text(Copy.text("prefs.tcmHint"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .onChange(of: enableTCMFeatures) { _, newValue in
                    userProfile?.enableTCMFeatures = newValue
                }
                
                Toggle(isOn: Binding(
                    get: { enableWeatherTracking },
                    set: { newValue in
                        if newValue && !premiumManager.isPremium {
                            showSubscription = true
                        } else {
                            enableWeatherTracking = newValue
                            userProfile?.enableWeatherTracking = newValue
                        }
                    }
                )) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(Copy.text("prefs.track"))
                                .font(.body)
                            Text(Copy.text("prefs.trackHint"))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        if !premiumManager.isPremium {
                            PremiumBadge()
                        }
                    }
                }
            }
            
            Section {
                Picker(Copy.text("prefs.scale"), selection: $painScoreStyle) {
                    Text(Copy.text("prefs.vas")).tag(PainScoreStyle.vas)
                    Text(Copy.text("prefs.nrs")).tag(PainScoreStyle.nrs)
                }
                .pickerStyle(.inline)
            } header: {
                Text(Copy.text("prefs.pain"))
            } footer: {
                Text(Copy.text("prefs.scales"))
            }
        }
        .navigationTitle(Copy.text("prefs.featureConfig"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if let profile = userProfile {
                enableTCMFeatures = profile.enableTCMFeatures
                enableWeatherTracking = profile.enableWeatherTracking
            }
        }
        .sheet(isPresented: $showSubscription) {
            SubscriptionView()
        }
    }
}

enum PainScoreStyle: String {
    case vas = "VAS"
    case nrs = "NRS"
}

// MARK: - Apple 健康数据设置

struct HealthDataSettingsView: View {
    @State private var cycleManager = MenstrualCycleManager.shared
    @State private var premiumManager = PremiumManager.shared
    @State private var showSubscription = false
    
    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "heart.circle.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.pink)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.text("prefs.health"))
                            .font(.headline)
                        Text(Copy.text("prefs.read"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            
            Section(Copy.text("prefs.connection")) {
                HStack {
                    Label(Copy.text("prefs.available"), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(cycleManager.isAvailable ? .green : .secondary)
                    Spacer()
                    Text(cycleManager.isAvailable ? Copy.text("prefs.supported") : Copy.text("prefs.unsupported"))
                        .foregroundStyle(.secondary)
                }
                
                HStack {
                    Label(Copy.text("prefs.access"), systemImage: cycleManager.isAuthorized ? "lock.open.fill" : "lock.fill")
                        .foregroundStyle(cycleManager.isAuthorized ? .green : .orange)
                    Spacer()
                    if cycleManager.isAuthorized {
                        Text(Copy.text("prefs.requested"))
                            .foregroundStyle(.secondary)
                    } else {
                        Button(Copy.text("prefs.request")) {
                            Task {
                                await cycleManager.requestAuthorization()
                            }
                        }
                        .font(.subheadline)
                    }
                }
            }
            
            Section {
                Label(Copy.text("prefs.flow"), systemImage: "calendar.circle")
                
                HStack {
                    Text(Copy.text("prefs.purpose"))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(Copy.text("prefs.compare"))
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                }
                
                HStack {
                    Text(Copy.text("prefs.writes"))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(Copy.text("prefs.none"))
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                }
            } header: {
                Text(Copy.text("prefs.types"))
            } footer: {
                Text(Copy.text("prefs.readOnly"))
            }
            
            Section {
                Label(Copy.text("prefs.onDevice"), systemImage: "iphone")
                Label(Copy.text("prefs.upload"), systemImage: "xmark.icloud")
                Label(Copy.text("prefs.ads"), systemImage: "hand.raised.fill")
            } header: {
                Text(Copy.text("prefs.privacy"))
            } footer: {
                Text(Copy.text("prefs.manageHealth"))
            }
            
            if !premiumManager.isPremium {
                Section {
                    Button {
                        showSubscription = true
                    } label: {
                        HStack {
                            Label(Copy.text("prefs.upgrade"), systemImage: "crown.fill")
                                .foregroundStyle(.orange)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                } footer: {
                    Text(Copy.text("prefs.upgradeHint"))
                }
            }
        }
        .navigationTitle(Copy.text("profile.health"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showSubscription) {
            SubscriptionView()
        }
    }
}

// MARK: - 关于页面

struct AboutView: View {
    let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    
    #if DEBUG
    @State private var logoTapCount = 0
    @State private var showTestView = false
    @State private var showDevModeHint = false
    #endif
    
    var body: some View {
        List {
            Section {
                VStack(spacing: AppSpacing.medium) {
                    // 使用应用图标
                    Image("AppLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 100, height: 100)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        #if DEBUG
                        .onTapGesture {
                            logoTapCount += 1
                            if logoTapCount >= 3 {
                                showTestView = true
                                logoTapCount = 0
                            }
                        }
                        .sensoryFeedback(.impact, trigger: logoTapCount)
                        #endif
                    
                    Text(Copy.text("app.name"))
                        .font(.title2.bold())
                    
                    Text("\(Copy.text("prefs.version")) \(appVersion) (\(buildNumber))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    #if DEBUG
                    if showDevModeHint {
                        Text("💡 连续点击图标3次可进入测试模式")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .transition(.opacity)
                    }
                    #endif
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, AppSpacing.large)
            }
            
            Section(Copy.text("prefs.intro")) {
                Text(Copy.text("prefs.purposeApp"))
                    .font(.body)
                    .foregroundColor(.secondary)
            }
            
            Section(Copy.text("prefs.main")) {
                Label(Copy.text("prefs.entry"), systemImage: "pencil.and.list.clipboard")
                Label(Copy.text("prefs.weatherKit"), systemImage: "cloud.sun.fill")
                Label(Copy.text("prefs.frequency"), systemImage: "exclamationmark.triangle.fill")
                Label(Copy.text("prefs.periods"), systemImage: "heart.circle.fill")
                Label(Copy.text("prefs.charts"), systemImage: "chart.bar.fill")
                Label(Copy.text("prefs.pdf"), systemImage: "doc.fill")
                Label(Copy.text("prefs.devices"), systemImage: "icloud.fill")
            }
            
            Section(Copy.text("prefs.health")) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(Copy.text("prefs.flowInfo"))
                        .font(.body)
                        .foregroundColor(.secondary)
                    Text(Copy.text("prefs.noWrites"))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Section(Copy.text("prefs.weatherSource")) {
                WeatherAttribution(style: .full)
            }
            
            Section(Copy.text("prefs.tech")) {
                HStack {
                    Text(Copy.text("prefs.ui"))
                    Spacer()
                    Text("SwiftUI")
                        .foregroundColor(.secondary)
                }
                
                HStack {
                    Text(Copy.text("prefs.persistence"))
                    Spacer()
                    Text("SwiftData")
                        .foregroundColor(.secondary)
                }
                
                HStack {
                    Text(Copy.text("prefs.minimum"))
                    Spacer()
                    Text("iOS 17.6+")
                        .foregroundColor(.secondary)
                }
            }
            
            Section(Copy.text("prefs.privacyTitle")) {
                Text(Copy.text("prefs.privacyNote"))
                    .font(.body)
                    .foregroundColor(.secondary)
            }
            
            Section {
                Link(destination: URL(string: "https://harrysxu.github.io/MigraineNoteIOS/pages/support.html")!) {
                    Label(Copy.text("prefs.guide"), systemImage: "book.fill")
                }
                
                Link(destination: URL(string: "https://github.com/harrysxu/MigraineNoteIOS")!) {
                    Label(Copy.text("prefs.code"), systemImage: "chevron.left.forwardslash.chevron.right")
                }
                
                Link(destination: URL(string: "mailto:ailehuoquan@163.com")!) {
                    Label(Copy.text("prefs.contact"), systemImage: "envelope.fill")
                }
            }
        }
        .navigationTitle(Copy.text("prefs.about"))
        .navigationBarTitleDisplayMode(.inline)
        #if DEBUG
        .navigationDestination(isPresented: $showTestView) {
            TestDataView()
        }
        .onAppear {
            // 延迟显示提示，给用户一点暗示
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                withAnimation {
                    showDevModeHint = true
                }
                // 3秒后隐藏提示
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    withAnimation {
                        showDevModeHint = false
                    }
                }
            }
        }
        #endif
    }
}

// MARK: - Previews

#Preview("设置主页") {
    SettingsView()
}
