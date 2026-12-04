[CmdletBinding()]
param(
  [switch]$SkipAssemble,
  [switch]$IncludeKeywordProbe,
  [string]$QuestShellRecenterUpstreamRoot
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

if ($PSVersionTable.PSEdition -ne 'Core' -or $PSVersionTable.PSVersion -lt [version]'7.6') {
  throw 'Rusty Kiosk checks require PowerShell 7.6 or newer through pwsh.'
}
& (Join-Path $PSScriptRoot 'Test-QuestNavigatorVisibility.ps1') -RepoRoot $repoRoot
& (Join-Path $PSScriptRoot 'Test-QuestShellContext.ps1') -RepoRoot $repoRoot
& (Join-Path $PSScriptRoot 'Test-RustyKioskShellCompanionQuarantine.ps1')
$priorQuestRecenterRoot = $env:QUEST_SHELL_RECENTER_UPSTREAM_ROOT
try {
  if ($QuestShellRecenterUpstreamRoot) {
    $env:QUEST_SHELL_RECENTER_UPSTREAM_ROOT = (Resolve-Path -LiteralPath $QuestShellRecenterUpstreamRoot).Path
  }
  & python -B -m unittest discover -s (Join-Path $repoRoot 'examples/quest-shell-recenter/tests') -v
  if ($LASTEXITCODE -ne 0) { throw 'Quest shell recenter developer consumer checks failed.' }
} finally {
  $env:QUEST_SHELL_RECENTER_UPSTREAM_ROOT = $priorQuestRecenterRoot
}

$manifestPath = Join-Path $repoRoot 'app\src\main\AndroidManifest.xml'
$serviceXmlPath = Join-Path $repoRoot 'app\src\main\res\xml\kiosk_accessibility_service.xml'
$serviceSourcePath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\KioskAccessibilityService.kt'
$activitySourcePath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\RustyKioskActivity.kt'
$passthroughSourcePath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\RustyKioskPassthrough.kt'
$setupBridgePath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\SetupHelperControlBridge.kt'
$setupManifestPath = Join-Path $repoRoot 'setup-helper\src\main\AndroidManifest.xml'
$setupSourcePath = Join-Path $repoRoot 'setup-helper\src\main\java\io\github\mesmerprism\rustykiosk\setuphelper\SetupOperations.kt'
$cliContractPath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\RustyKioskCliContract.kt'
$operatorProviderPath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\RustyKioskOperatorProvider.kt'
$operatorBridgeServicePath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\OperatorBridgeService.kt'
$operatorBridgeSettingsPath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\OperatorBridgeSettings.kt'
$operatorBridgeAuthPath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\OperatorBridgeAuth.kt'
$operatorSessionStorePath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\OperatorBridgeSessionStore.kt'
$installCommitmentPath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\RustyKioskInstallCommitment.kt'
$installerPath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\RustyKioskInstaller.kt'
$activeRequirementPath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\ActiveLaunchRequirement.kt'
$activeRequirementAndroidPath = Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\ActiveLaunchRequirementAndroid.kt'
$directBootstrapContractPath = Join-Path $repoRoot 'references\rusty-kiosk-direct-usb-bootstrap-contract.v2.json'
$foregroundSignalProviderPath =
  Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\ForegroundSignalProvider.kt'
$foregroundSignalAdmissionPath =
  Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\ForegroundSignalAdmissionPolicy.kt'
$packageSigningIdentityPath =
  Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\PackageSigningIdentity.kt'
$foregroundSignalClientPath =
  Join-Path $repoRoot 'foreground-signal-client\src\main\java\io\github\mesmerprism\rustykiosk\foregroundsignal\ForegroundSignalClient.java'
$foregroundSignalDocPath = Join-Path $repoRoot 'docs\FOREGROUND_SIGNAL.md'
$architecturePath = Join-Path $repoRoot 'docs\ARCHITECTURE.md'
$readmePath = Join-Path $repoRoot 'README.md'
$agentNotesPath = Join-Path $repoRoot 'AGENTS.md'
$releaseVersionModulePath = Join-Path $repoRoot 'tools\RustyKiosk.ReleaseVersion.psm1'
$releaseStagePath = Join-Path $repoRoot 'tools\Stage-ReleaseBundle.ps1'
$labsOwnerMetadataModulePath = Join-Path $repoRoot 'tools\RustyKiosk.LabsOwnerMetadata.psm1'
$labsOwnerMetadataValidatorPath = Join-Path $repoRoot 'tools\Test-KioskLabsOwnerMetadata.ps1'
$labsReleaseReadbackModulePath =
  Join-Path $repoRoot 'tools\RustyKiosk.LabsReleaseReadback.psm1'
$labsReleaseReadbackTestPath =
  Join-Path $repoRoot 'tools\checks\Test-LabsReleaseReadback.ps1'
$releaseWorkflowStructureTestPath =
  Join-Path $repoRoot 'tools\checks\Test-ReleaseWorkflowStructure.ps1'
$appLaunchOptionsBoundaryTestPath =
  Join-Path $repoRoot 'tools\checks\Test-AppLaunchOptionsBoundary.ps1'
$labsReleaseWorkflowPath = Join-Path $repoRoot '.github\workflows\release-labs.yml'
$stableReleaseWorkflowPath = Join-Path $repoRoot '.github\workflows\release.yml'
$ciWorkflowPath = Join-Path $repoRoot '.github\workflows\ci.yml'
$labsLauncherCandidatePath =
  Join-Path $repoRoot 'tools\Prepare-RustyKioskLauncherLabsCandidate.ps1'
$releaseSignerPolicyPath = Join-Path $repoRoot 'release\kiosk-release-signer-policy.v1.json'
$appBuildPath = Join-Path $repoRoot 'app\build.gradle.kts'
$setupHelperBuildPath = Join-Path $repoRoot 'setup-helper\build.gradle.kts'
$foregroundSignalContractPath =
  Join-Path $repoRoot 'foreground-signal-client\src\main\java\io\github\mesmerprism\rustykiosk\foregroundsignal\ForegroundSignalContract.java'
$foregroundSignalManifestPath =
  Join-Path $repoRoot 'foreground-signal-client\src\main\AndroidManifest.xml'
$foregroundSignalBuildPath =
  Join-Path $repoRoot 'foreground-signal-client\build.gradle.kts'
$cliDebugManifestPath = Join-Path $repoRoot 'app\src\debug\AndroidManifest.xml'
$cliActivityPath = Join-Path $repoRoot 'app\src\debug\java\io\github\mesmerprism\rustykiosk\RustyKioskCliActivity.kt'
$guardCliReceiverPath = Join-Path $repoRoot 'app\src\debug\java\io\github\mesmerprism\rustykiosk\RustyKioskGuardCliReceiver.kt'
$cliScriptPath = Join-Path $repoRoot 'tools\Invoke-RustyKioskCli.ps1'
$homeScriptPath = Join-Path $repoRoot 'tools\Invoke-RustyKioskHome.ps1'
$guardCliScriptPath = Join-Path $repoRoot 'tools\Invoke-RustyKioskGuardCli.ps1'
$provisionScriptPath = Join-Path $repoRoot 'tools\Provision-RustyKiosk.ps1'
$launcherManifestPath = Join-Path $repoRoot 'launcher\src\main\AndroidManifest.xml'
$launcherBuildPath = Join-Path $repoRoot 'launcher\build.gradle.kts'
$launcherTrustManifestPath =
  Join-Path $repoRoot 'launcher\trust\rusty-kiosk-v0.6.4-bundle-manifest.json'
$launcherTrustProvenancePath = Join-Path $repoRoot 'launcher\trust\README.md'
$launcherActivityPath =
  Join-Path $repoRoot 'launcher\src\main\java\io\github\mesmerprism\rustykiosk\launcher\RustyKioskLauncherActivity.java'

$serviceXml = Get-Content -Raw -LiteralPath $serviceXmlPath
if ($serviceXml -notmatch 'canRetrieveWindowContent="false"') {
  throw 'Accessibility service must keep UI-content retrieval disabled.'
}
if ($serviceXml -match 'canPerformGestures="true"') {
  throw 'Accessibility gestures are outside Rusty Kiosk scope.'
}

$serviceSource = Get-Content -Raw -LiteralPath $serviceSourcePath
$forbiddenAccessibilityTokens = @(
  'rootInActiveWindow',
  'findAccessibilityNodeInfos',
  'performAction(',
  'performGlobalAction(',
  'dispatchGesture('
)
foreach ($token in $forbiddenAccessibilityTokens) {
  if ($serviceSource.Contains($token, [StringComparison]::Ordinal)) {
    throw "Forbidden Accessibility capability found: $token"
  }
}
foreach ($token in @('disableSelf()', 'user-disabled-accessibility')) {
  if (-not $serviceSource.Contains($token, [StringComparison]::Ordinal)) {
    throw "Accessibility must keep the direct user-disable path: $token"
  }
}
foreach ($token in @(
  'ForegroundSignalRouter.attach(this)',
  'ForegroundSignalRouter.detach(this)',
  'GuardWindowEventPolicy.shouldObserve',
  'observeForegroundLoss',
  'config.generation != signal.generation',
  'exactHome = false'
)) {
  if (-not $serviceSource.Contains($token, [StringComparison]::Ordinal)) {
    throw "The generation-bound advisory foreground route is missing: $token"
  }
}
$activitySource = Get-Content -Raw -LiteralPath $activitySourcePath
foreach ($token in @(
  'RustyKioskPassthroughController',
  'KioskPassthroughStyle.NATURAL',
  'KioskPassthroughStyle.CONTOUR_LUT'
)) {
  if (-not $activitySource.Contains($token, [StringComparison]::Ordinal)) {
    throw "Spatial activity is missing the passthrough control path: $token"
  }
}
foreach ($token in @(
  'ACTION_APPLICATION_DETAILS_SETTINGS',
  'Allow restricted settings',
  'ACCESSIBILITY_RESTRICTED_SETTINGS_GUIDANCE'
)) {
  if (-not $activitySource.Contains($token, [StringComparison]::Ordinal)) {
    throw "The wearer-visible restricted Accessibility recovery route is missing: $token"
  }
}
if ($activitySource -match 'skybox|Composition\.glxf|collab_room') {
  throw 'The one-panel example must not restore a room or skybox.'
}
$passthroughSource = Get-Content -Raw -LiteralPath $passthroughSourcePath
foreach ($token in @(
  'scene.enablePassthrough(true)',
  'scene.setPassthroughLUT(lut)',
  'scene.isSystemPassthroughEnabled()',
  'private var activeLut: Lut?',
  'neighborhoodEdgeDetection=false'
)) {
  if (-not $passthroughSource.Contains($token, [StringComparison]::Ordinal)) {
    throw "The Spatial SDK passthrough implementation is missing: $token"
  }
}

$manifest = Get-Content -Raw -LiteralPath $manifestPath
if ($manifest -notmatch 'com\.oculus\.feature\.PASSTHROUGH') {
  throw 'The app manifest must declare the Meta passthrough capability.'
}
if ($manifest -match 'android\.app\.role\.HOME|android\.intent\.category\.HOME') {
  throw 'Rusty Kiosk must not claim the Android HOME role.'
}
if ($manifest -match 'android\.permission\.WRITE_SECURE_SETTINGS') {
  throw 'The main Rusty Kiosk APK must not receive broad secure-settings authority.'
}
if ($manifest -notmatch '\$\{setupControlPermission\}') {
  throw 'The main app is missing its same-signer setup control permission.'
}
if ($manifest -match 'com\.termux|RUN_COMMAND') {
  throw 'The product manifest must not depend on Termux.'
}
if ($manifest -match 'RustyKioskCliActivity|RustyKioskGuardCliReceiver') {
  throw 'The release/main manifest must not contain the debug CLI boundary.'
}
foreach ($pattern in @(
  'RustyKioskOperatorProvider',
  '${operatorAuthority}',
  'android:permission="android.permission.DUMP"',
  'ForegroundSignalProvider',
  '${foregroundSignalAuthority}',
  'io.github.mesmerprism.rustykiosk.FOREGROUND_SIGNAL_PROTOCOL',
  'tools:node="remove"'
)) {
  if ($manifest -notmatch [Regex]::Escape($pattern)) {
    throw "The release host-operator manifest boundary is missing: $pattern"
  }
}

$foregroundSignalProvider = Get-Content -Raw -LiteralPath $foregroundSignalProviderPath
$foregroundSignalAdmission = Get-Content -Raw -LiteralPath $foregroundSignalAdmissionPath
$packageSigningIdentity = Get-Content -Raw -LiteralPath $packageSigningIdentityPath
$foregroundSignalClient = Get-Content -Raw -LiteralPath $foregroundSignalClientPath
$foregroundSignalDoc = Get-Content -Raw -LiteralPath $foregroundSignalDocPath
$architecture = Get-Content -Raw -LiteralPath $architecturePath
$readme = Get-Content -Raw -LiteralPath $readmePath
$foregroundSignalContract = Get-Content -Raw -LiteralPath $foregroundSignalContractPath
$foregroundSignalManifest = Get-Content -Raw -LiteralPath $foregroundSignalManifestPath
$foregroundSignalBuild = Get-Content -Raw -LiteralPath $foregroundSignalBuildPath
foreach ($token in @(
  'Binder.getCallingUid()',
  'callingPackage',
  'getPackagesForUid(callingUid)',
  'ForegroundSignalAdmissionPolicy.accepts',
  'installedSigningIdentity',
  'installedPackageLastUpdateTime',
  'installedPackageVersionCode',
  'ForegroundSignalRouter.dispatch',
  'supports call() only'
)) {
  if (-not $foregroundSignalProvider.Contains($token, [StringComparison]::Ordinal)) {
    throw "The authenticated foreground-signal provider boundary is missing: $token"
  }
}
foreach ($token in @(
  'packagesForCallingUid == setOf(armedTargetPackage)',
  'armedSigningIdentity == installedSigningIdentity',
  'armedPackageLastUpdateTime == installedPackageLastUpdateTime',
  'armedPackageVersionCode == installedPackageVersionCode',
  'requestedProtocolVersion == ForegroundSignalContract.PROTOCOL_VERSION'
)) {
  if (-not $foregroundSignalAdmission.Contains($token, [StringComparison]::Ordinal)) {
    throw "The fail-closed foreground-signal admission policy is missing: $token"
  }
}
foreach ($token in @(
  'PackageManager.GET_SIGNING_CERTIFICATES',
  'signingCertificateHistory',
  'hasMultipleSigners()',
  'packageInfo.lastUpdateTime',
  'packageInfo.longVersionCode',
  'MessageDigest.getInstance("SHA-256")'
)) {
  if (-not $packageSigningIdentity.Contains($token, [StringComparison]::Ordinal)) {
    throw "The launch/call signing-identity binding is missing: $token"
  }
}
foreach ($token in @(
  'notifyApplicationForegroundLost',
  'application-foreground-callback',
  'SystemClock.elapsedRealtimeNanos()',
  'ForegroundSignalContract.METHOD_FOREGROUND_LOST'
)) {
  if (-not $foregroundSignalClient.Contains($token, [StringComparison]::Ordinal)) {
    throw "The engine-neutral foreground-signal client is missing: $token"
  }
}
if ($foregroundSignalClient.Contains('onTopResumedActivityChanged', [StringComparison]::Ordinal)) {
  throw 'The client must not infer application foreground loss from an Activity callback.'
}
if (
  -not $foregroundSignalDoc.Contains(
    '`Activity.onTopResumedActivityChanged(false)` is not an application-level',
    [StringComparison]::Ordinal
  ) -or
  -not $readme.Contains(
    'A raw Activity top-resumed callback is',
    [StringComparison]::Ordinal
  ) -or
  -not $readme.Contains(
    'deliberately insufficient because it also fires during same-package Activity',
    [StringComparison]::Ordinal
  ) -or
  -not $architecture.Contains(
    'app-owned aggregate lifecycle or engine signal',
    [StringComparison]::Ordinal
  ) -or
  $architecture.Contains(
    'stable top-resumed interval',
    [StringComparison]::Ordinal
  )
) {
  throw 'The Activity-handoff boundary must remain explicit in public documentation.'
}
foreach ($token in @(
  'io.github.mesmerprism.rustykiosk.FOREGROUND_SIGNAL_PROTOCOL',
  '${foregroundSignalProviderAuthority}',
  'android:value="2"'
)) {
  if (-not $foregroundSignalManifest.Contains($token, [StringComparison]::Ordinal)) {
    throw "The foreground-signal capability manifest is missing: $token"
  }
}
foreach ($token in @(
  'rustyKioskProductChannel',
  'orElse("stable")',
  'it == "stable" || it == "labs"',
  'io.github.mesmerprism.rustykiosk.foreground-signal',
  'io.github.mesmerprism.rustykiosk.labs.foreground-signal',
  'buildConfigField("String", "PROVIDER_AUTHORITY"'
)) {
  if (-not $foregroundSignalBuild.Contains($token, [StringComparison]::Ordinal)) {
    throw "The channel-bound foreground-signal client build is missing: $token"
  }
}
if (-not $foregroundSignalContract.Contains(
    'BuildConfig.PROVIDER_AUTHORITY', [StringComparison]::Ordinal)) {
  throw 'The foreground-signal client contract must use the build-bound provider authority.'
}
if (
  $foregroundSignalContract.Contains('LEGACY_PROTOCOL', [StringComparison]::Ordinal) -or
  $foregroundSignalContract.Contains('SYSTEM_MENU_OPENED', [StringComparison]::Ordinal) -or
  $foregroundSignalClient.Contains('notifySystemMenuOpened', [StringComparison]::Ordinal) -or
  $foregroundSignalProvider.Contains('LEGACY_PROTOCOL', [StringComparison]::Ordinal)
) {
  throw 'The consolidated foreground-signal surface must remain protocol-v2-only.'
}

$cliDebugManifest = Get-Content -Raw -LiteralPath $cliDebugManifestPath
foreach ($pattern in @(
  'RustyKioskCliActivity',
  'RustyKioskGuardCliReceiver',
  'android:exported="true"',
  'android:permission="android.permission.DUMP"'
)) {
  if ($cliDebugManifest -notmatch [Regex]::Escape($pattern)) {
    throw "The debug CLI manifest boundary is missing: $pattern"
  }
}

$cliActivity = Get-Content -Raw -LiteralPath $cliActivityPath
$guardCliReceiver = Get-Content -Raw -LiteralPath $guardCliReceiverPath
$cliContract = Get-Content -Raw -LiteralPath $cliContractPath
$operatorProvider = Get-Content -Raw -LiteralPath $operatorProviderPath
$operatorBridgeService = Get-Content -Raw -LiteralPath $operatorBridgeServicePath
$operatorBridgeSettings = Get-Content -Raw -LiteralPath $operatorBridgeSettingsPath
$operatorBridgeAuth = Get-Content -Raw -LiteralPath $operatorBridgeAuthPath
$operatorSessionStore = Get-Content -Raw -LiteralPath $operatorSessionStorePath
$installCommitment = Get-Content -Raw -LiteralPath $installCommitmentPath
$installer = Get-Content -Raw -LiteralPath $installerPath
$activeRequirement = Get-Content -Raw -LiteralPath $activeRequirementPath
$activeRequirementSurface = $activeRequirement + (Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'app\src\main\java\io\github\mesmerprism\rustykiosk\CatalogModels.kt'))
$activeRequirementAndroid = Get-Content -Raw -LiteralPath $activeRequirementAndroidPath
$directBootstrapContract = Get-Content -Raw -LiteralPath $directBootstrapContractPath | ConvertFrom-Json
$cliScript = Get-Content -Raw -LiteralPath $cliScriptPath
foreach ($token in @('RustyKioskCliProtocol.parse', 'RustyKioskCliStore(this).enqueue')) {
  if (-not $cliActivity.Contains($token, [StringComparison]::Ordinal)) {
    throw "The debug CLI admission adapter is missing: $token"
  }
}
foreach ($token in @(
  'rusty.kiosk.host_operator.v4',
  'METHOD_TAG_READ',
  'METHOD_TAG_WRITE_BEGIN',
  'METHOD_TAG_WRITE_CHUNK',
  'METHOD_TAG_WRITE_COMMIT',
  'TagFileCodec.MAX_BYTES',
  'MessageDigest.getInstance("SHA-256")',
  'TagFileStore(providerContext).replaceJson'
)) {
  if (-not $operatorProvider.Contains($token, [StringComparison]::Ordinal)) {
    throw "The bounded host tag-transfer contract is missing: $token"
  }
}
if ($directBootstrapContract.schema -ne 'rusty.kiosk.direct_usb_bootstrap_contract.v2' -or
    $directBootstrapContract.host_provider_schema -ne 'rusty.kiosk.host_operator.v4' -or
    $directBootstrapContract.bootstrap_result_schema -ne 'rusty.kiosk.direct_usb_bootstrap.v2' -or
    $directBootstrapContract.direct_operator_schema -ne 'rusty.kiosk.direct_operator.v2' -or
    $directBootstrapContract.enable.operation_id_transport -ne 'content-provider-arg' -or
    $directBootstrapContract.disable.operation_id_transport -ne 'content-provider-arg' -or
    $directBootstrapContract.disable.extras.expected_bridge_generation -ne 'long' -or
    $directBootstrapContract.disable.extras.session_id -ne 'string' -or
    $directBootstrapContract.authenticated_status_confirmation.required_fields.bridge_generation -ne 'exact-bootstrap-long' -or
    $directBootstrapContract.authenticated_status_confirmation.required_fields.session_id -ne 'exact-bootstrap-session-id' -or
    $directBootstrapContract.recover_disable.operation_id_transport -ne 'content-provider-arg' -or
    $directBootstrapContract.recover_disable.returns_session_secret -ne $false -or
    $directBootstrapContract.recover_disable.returns_pairing_code -ne $false -or
    $directBootstrapContract.cleanup_ownership.secret_retained -ne $false -or
    $directBootstrapContract.cleanup_ownership.successful_cleanup_consumes_after_stopped_readback -ne $true -or
    $directBootstrapContract.operation_replay.scope -ne 'app-private-bootstrap-issuance-epoch' -or
    $directBootstrapContract.operation_replay.max_operation_ids -ne 4096 -or
    $directBootstrapContract.operation_replay.eviction -ne 'none' -or
    $directBootstrapContract.operation_replay.saturation -ne 'fail-closed-until-new-bootstrap-issuance-epoch' -or
    $directBootstrapContract.operation_replay.bridge_generation_change_clears_ids -ne $false -or
    $directBootstrapContract.operation_replay.stored_state_schema -ne 'rusty.kiosk.operator_session_state.v1' -or
    $directBootstrapContract.operation_replay.array_initialization -ne 'fresh-state-only' -or
    $directBootstrapContract.direct_install.copy_rule -ne 'same-opened-handle-count-and-digest-verified-before-packageinstaller-commit' -or
    $directBootstrapContract.direct_install.abandon_failure_present_or_unknown -ne 'cleanup-required-incomplete' -or
    $directBootstrapContract.direct_install.cleanup_retry_starts_second_install -ne $false -or
    $directBootstrapContract.direct_install.cleanup_retry_binding -ne 'exact-ordered-name-bytes-sha256-and-canonical-sha256' -or
    $directBootstrapContract.direct_install.stored_receipt_schema -ne 'rusty.kiosk.local_install_state.v2' -or
    $directBootstrapContract.direct_install.damaged_existing_receipt -ne 'fail-closed-without-new-session' -or
    $directBootstrapContract.direct_install.stored_binding_exported_in_public_receipt -ne $false -or
    $directBootstrapContract.status_returns_secret -ne $false -or
    $directBootstrapContract.persistent_pairing_code_exported -ne $false) {
  throw 'The Kiosk/QFM Direct USB bootstrap fixture does not match the fixed v2 wire contract.'
}
foreach ($token in @('DIRECT_BOOTSTRAP_SCHEMA', 'operationIdArg', 'EXTRA_SESSION_ID', 'EXTRA_EXPECTED_BRIDGE_GENERATION')) {
  if (-not $operatorProvider.Contains($token, [StringComparison]::Ordinal)) {
    throw "The provider implementation does not match the checked Direct USB fixture: $token"
  }
}
foreach ($token in @('.put("bridge_generation", snapshot.bridgeGeneration)', '.put("session_id", auth.sessionId')) {
  if (-not $operatorBridgeService.Contains($token, [StringComparison]::Ordinal)) {
    throw "Authenticated Direct status cannot confirm the bootstrap binding: $token"
  }
}
foreach ($token in @(
  'METHOD_REQUEST_STATUS',
  'METHOD_CANCEL',
  'METHOD_DIRECT_STATUS',
  'METHOD_DIRECT_ENABLE',
  'METHOD_DIRECT_DISABLE',
  'METHOD_DIRECT_RECOVER_DISABLE',
  'session_secret_base64',
  'enabled_by_request',
  'expected_bridge_generation'
)) {
  if (-not $operatorProvider.Contains($token, [StringComparison]::Ordinal)) {
    throw "The v4 host operator lifecycle/bootstrap contract is missing: $token"
  }
}
foreach ($token in @(
  'SESSION_SECRET_BYTES = 32',
  'MAX_CONCURRENT_SESSIONS',
  'MAX_ISSUES_PER_WINDOW',
  'MAX_OPERATION_IDS_PER_EPOCH = 4096',
  'OperatorBridgeOperationLedgerPolicy',
  'requireEpoch',
  'return current + operationId',
  'OperatorBridgeStateShapePolicy',
  'STATE_SCHEMA = "rusty.kiosk.operator_session_state.v1"',
  'root.getJSONArray(KEY_ISSUED_OPERATIONS)',
  'The bootstrap session and operation ledger could not be persisted.',
  'bridge_generation',
  'issued_operations',
  'first_used_at_ms',
  'last_revoked_at_ms',
  'last_observed_wall_ms',
  'cleanup_ownerships',
  'enabled_by_request'
)) {
  if (-not $operatorSessionStore.Contains($token, [StringComparison]::Ordinal)) {
    throw "The bounded ephemeral direct-session policy is missing: $token"
  }
}
if ($operatorSessionStore.Contains('root.optJSONArray(KEY_ISSUED_OPERATIONS) ?: JSONArray()', [StringComparison]::Ordinal)) {
  throw 'The durable operation replay ledger must not reset a present wrong-type field to empty.'
}
foreach ($token in @(
  'copyVerified',
  'MessageDigest.getInstance("SHA-256")',
  'commitment.bytes',
  'commitment.sha256',
  'RustyKioskInstallCommitmentManifestPolicy',
  'canonicalSha256',
  'matchesBoundManifest'
)) {
  if (-not $installCommitment.Contains($token, [StringComparison]::Ordinal)) {
    throw "The immutable direct-install commitment boundary is missing: $token"
  }
}
if (-not $installer.Contains('RustyKioskInstallProcessLock.monitor', [StringComparison]::Ordinal)) {
  throw 'The process-wide direct-install request-id boundary is missing.'
}
foreach ($token in @(
  'cleanup-required',
  'retryCleanupIfRequired',
  'installer.mySessions',
  'cleanupConfirmed',
  'RustyKioskInstallReceiptRead.Damaged',
  'rusty.kiosk.local_install_state.v2',
  'commitment_sha256',
  'toStoredJson',
  'An interrupted temporary install receipt exists.',
  'incomingCommitments'
)) {
  if (-not $installer.Contains($token, [StringComparison]::Ordinal)) {
    throw "The fail-closed PackageInstaller cleanup boundary is missing: $token"
  }
}
foreach ($token in @(
  'OperatorRequestProcessLock.monitor',
  '.putLong(KEY_ACTIVE_EXPIRES_AT_MS, expiresAt)',
  'canClaim(now, activeEnqueued, activeExpiry)'
)) {
  if (-not $cliContract.Contains($token, [StringComparison]::Ordinal)) {
    throw "The process-wide request lifecycle/expiry boundary is missing: $token"
  }
}
foreach ($token in @(
  'running_generation',
  'OperatorBridgeActionPolicy.isTransitionConverged',
  'EXTRA_EXPECTED_GENERATION'
)) {
  if (-not $operatorBridgeSettings.Contains($token, [StringComparison]::Ordinal) -and
      -not $operatorBridgeService.Contains($token, [StringComparison]::Ordinal)) {
    throw "The generation-bound Direct Link service boundary is missing: $token"
  }
}
foreach ($token in @(
  'HEADER_SESSION_ID',
  'recordAuthenticatedSessionUse',
  'PATH_KIOSK_REQUEST_STATUS',
  'PATH_KIOSK_CANCEL'
)) {
  if (-not $operatorBridgeService.Contains($token, [StringComparison]::Ordinal) -and
      -not $cliContract.Contains($token, [StringComparison]::Ordinal) -and
      -not $operatorBridgeAuth.Contains($token, [StringComparison]::Ordinal)) {
    throw "The authenticated Direct Link lifecycle projection is missing: $token"
  }
}
foreach ($token in @('ANY("any"', 'WIFI_ON("wifi-on"', 'WIFI_OFF("wifi-off"', 'PendingRequirementLaunch')) {
  if (-not $activeRequirementSurface.Contains($token, [StringComparison]::Ordinal)) {
    throw "The dedicated three-state launch requirement is missing: $token"
  }
}
foreach ($token in @('WifiManager::class.java', 'isWifiEnabled', 'Settings.ACTION_WIFI_SETTINGS')) {
  if (-not $activeRequirementAndroid.Contains($token, [StringComparison]::Ordinal)) {
    throw "The fixed ordinary-Wi-Fi preflight/remediation boundary is missing: $token"
  }
}
foreach ($forbidden in @('setWifiEnabled', 'adb_wifi_enabled', 'ACTION_WIFI_ADD_NETWORKS')) {
  if ($activeRequirementAndroid.Contains($forbidden, [StringComparison]::Ordinal)) {
    throw "Active app requirements must not mutate or confuse ordinary Wi-Fi with Wi-Fi ADB: $forbidden"
  }
}
foreach ($token in @('EXTRA_VALUE_BASE64', 'Base64.decode')) {
  if (-not $cliActivity.Contains($token, [StringComparison]::Ordinal) -and
      -not $cliContract.Contains($token, [StringComparison]::Ordinal)) {
    throw "The CLI text transport is missing: $token"
  }
}
foreach ($token in @('ToBase64String', 'rusty_kiosk_cli_value_base64')) {
  if (-not $cliScript.Contains($token, [StringComparison]::Ordinal)) {
    throw "The host CLI text transport is missing: $token"
  }
}
foreach ($token in @('raw-shell', 'Runtime.getRuntime', 'ProcessBuilder', 'java.lang.Process')) {
  if ($cliActivity.Contains($token, [StringComparison]::Ordinal) -or
      $cliContract.Contains($token, [StringComparison]::Ordinal) -or
      $operatorProvider.Contains($token, [StringComparison]::Ordinal)) {
    throw "The debug CLI must not expose process or raw-shell authority: $token"
  }
}
foreach ($token in @(
  'RustyKioskCliProtocol.parse',
  'RustyKioskCliStore(providerContext).enqueue',
  'METHOD_INVOKE',
  'METHOD_RESULT',
  'RESULT_BASE64',
  'supports call() only'
)) {
  if (-not $operatorProvider.Contains($token, [StringComparison]::Ordinal)) {
    throw "The release host-operator boundary is missing: $token"
  }
}
foreach ($token in @(
  'ACTION_EXTERNAL_HOME_TRANSITION',
  'ACTION_INTERNAL_HOME_TRANSITION',
  'validRequestId'
)) {
  if (-not $guardCliReceiver.Contains($token, [StringComparison]::Ordinal) -and
      -not $serviceSource.Contains($token, [StringComparison]::Ordinal)) {
    throw "The exact guard CLI boundary is missing: $token"
  }
}
foreach ($token in @('CliValueRule', 'MAX_VALUE_LENGTH', 'MAX_RESULT_ENTRIES', 'visibleEntries')) {
  if (-not $cliContract.Contains($token, [StringComparison]::Ordinal)) {
    throw "The bounded CLI contract is missing: $token"
  }
}
if ($cliScript -notmatch '''-s'', \$Serial') {
  throw 'The Rusty Kiosk CLI wrapper must keep every ADB command serial-scoped.'
}
$homeScript = Get-Content -Raw -LiteralPath $homeScriptPath
foreach ($token in @('android.intent.action.MAIN', 'android.intent.category.HOME', '-s $Serial')) {
  if (-not $homeScript.Contains($token, [StringComparison]::Ordinal)) {
    throw "The typed Android HOME wrapper is missing: $token"
  }
}
$guardCliScript = Get-Content -Raw -LiteralPath $guardCliScriptPath
foreach ($token in @('-s $Serial', 'RustyKioskGuardCliReceiver', 'guard-last-result.json')) {
  if (-not $guardCliScript.Contains($token, [StringComparison]::Ordinal)) {
    throw "The exact guard CLI wrapper is missing: $token"
  }
}
foreach ($scriptPath in @($cliScriptPath, $homeScriptPath, $guardCliScriptPath)) {
  $scriptContent = Get-Content -Raw -LiteralPath $scriptPath
  if ($scriptContent -match 'shell\s+input|input\s+(tap|swipe|keyevent|text)') {
    throw "Wearer-equivalent CLI wrappers must not use input injection: $scriptPath"
  }
}

$setupBridge = Get-Content -Raw -LiteralPath $setupBridgePath
foreach ($token in @(
  'SetupHelperOperation',
  'REQUEST_WIFI_ADB',
  'ENABLE_WIFI_AFTER_BOOT',
  'DISABLE_WIFI_AFTER_BOOT',
  'ENABLE_ACCESSIBILITY',
  'DISABLE_ACCESSIBILITY',
  'CONTROL_PERMISSION'
)) {
  if (-not $setupBridge.Contains($token, [StringComparison]::Ordinal)) {
    throw "The fixed setup-helper bridge is missing: $token"
  }
}
foreach ($token in @('RUN_COMMAND', 'userCommand', 'rawShell', 'ProcessBuilder', 'Runtime.getRuntime')) {
  if ($setupBridge.Contains($token, [StringComparison]::Ordinal)) {
    throw "The setup-helper bridge must not expose an expandable command surface: $token"
  }
}

$setupManifest = Get-Content -Raw -LiteralPath $setupManifestPath
$setupSource = Get-Content -Raw -LiteralPath $setupSourcePath
foreach ($pattern in @(
  'android.permission.WRITE_SECURE_SETTINGS',
  'android.permission.RECEIVE_BOOT_COMPLETED',
  'android.permission.ACCESS_NETWORK_STATE',
  'android:permission="android.permission.BIND_JOB_SERVICE"',
  '.BootWifiRequestService',
  'android:protectionLevel="signature"',
  'android:permission="${setupControlPermission}"'
)) {
  if ($setupManifest -notmatch [Regex]::Escape($pattern)) {
    throw "The dedicated setup helper manifest is missing: $pattern"
  }
}
if ($setupManifest -match 'android.permission.INTERNET|android.intent.category.LAUNCHER') {
  throw 'The setup helper must remain non-networked and must not expose a launcher UI.'
}
foreach ($token in @(
  'ACCESSIBILITY_COMPONENT',
  'AccessibilityServiceList.enable',
  'AccessibilityServiceList.disable',
  'Settings.Global.ADB_ENABLED',
  'WIFI_ADB_SETTING',
  'ACTION_BOOT_COMPLETED'
)) {
  if (-not $setupSource.Contains($token, [StringComparison]::Ordinal)) {
    throw "The fixed setup helper is missing: $token"
  }
}
foreach ($token in @('ProcessBuilder', 'Runtime.getRuntime', 'java.lang.Process', 'startActivity(')) {
  if ($setupSource.Contains($token, [StringComparison]::Ordinal)) {
    throw "The setup helper contains forbidden generic authority: $token"
  }
}

$provisionScript = Get-Content -Raw -LiteralPath $provisionScriptPath
foreach ($token in @(
  '-s $Serial',
  'WRITE_SECURE_SETTINGS',
  'ACCESS_RESTRICTED_SETTINGS',
  'rustyKioskProductChannel',
  'io.github.mesmerprism.rustykiosk.labs',
  'setup-helper-debug.apk',
  'dumpsys package'
)) {
  if (-not $provisionScript.Contains($token, [StringComparison]::Ordinal)) {
    throw "The serial-scoped provisioning workflow is missing: $token"
  }
}
if ($provisionScript -match 'shell\s+input|input\s+(tap|swipe|keyevent|text)') {
  throw 'The provisioning workflow must not use input injection.'
}

$launcherManifest = Get-Content -Raw -LiteralPath $launcherManifestPath
$launcherBuild = Get-Content -Raw -LiteralPath $launcherBuildPath
$launcherTrustManifest =
  Get-Content -Raw -LiteralPath $launcherTrustManifestPath | ConvertFrom-Json
$launcherTrustProvenance = Get-Content -Raw -LiteralPath $launcherTrustProvenancePath
$launcherActivity = Get-Content -Raw -LiteralPath $launcherActivityPath
foreach ($token in @(
  '${kioskTargetPackage}',
  'com.oculus.intent.category.2D',
  'android.intent.category.LAUNCHER',
  'android.hardware.vr.headtracking',
  'com.oculus.supportedDevices',
  'android:excludeFromRecents="true"'
)) {
  if (-not $launcherManifest.Contains($token, [StringComparison]::Ordinal)) {
    throw "The native 2D launcher manifest is missing: $token"
  }
}
foreach ($token in @(
  'uses-permission',
  'QUERY_ALL_PACKAGES',
  '<service',
  '<provider',
  '<receiver',
  'com.oculus.intent.category.VR'
)) {
  if ($launcherManifest.Contains($token, [StringComparison]::Ordinal)) {
    throw "The native 2D launcher contains forbidden authority: $token"
  }
}
if (@([regex]::Matches($launcherManifest, '<package\s+android:name=')).Count -ne 1) {
  throw 'The native 2D launcher must query exactly one package.'
}
foreach ($token in @(
  'io.github.mesmerprism.rustykiosk.launcher',
  'io.github.mesmerprism.rustykiosk.launcher.labstore',
  'io.github.mesmerprism.rustykiosk.launcher.business',
  'RUSTY_KIOSK_LAUNCHER_DISTRIBUTION',
  'rusty-kiosk-v0.6.4-bundle-manifest.json',
  'expectedTargetSignerSha256'
)) {
  if (-not $launcherBuild.Contains($token, [StringComparison]::Ordinal)) {
    throw "The native 2D launcher build identity is missing: $token"
  }
}
if ($launcherBuild.Contains('RUSTY_KIOSK_LAUNCHER_APPLICATION_ID', [StringComparison]::Ordinal)) {
  throw 'The native 2D launcher must not accept an arbitrary application-id override.'
}
$trustedKioskApk = @(
  $launcherTrustManifest.files |
    Where-Object { $_.name -eq 'rusty-kiosk.apk' }
)
if (
  $launcherTrustManifest.schema -cne 'meta.quest.file_manager.rusty_kiosk_bundle.v1' -or
  $launcherTrustManifest.build_type -cne 'release' -or
  $launcherTrustManifest.version -cne '0.6.4' -or
  $launcherTrustManifest.source_url -cne 'https://github.com/MesmerPrism/Rusty-Kiosk' -or
  $launcherTrustManifest.source_revision -cne 'c00bfdb386850692ec977b7f3a22fb187ccc9450' -or
  $launcherTrustManifest.signer_sha256 -cne
    '423d20004c79dd140c692e31aa80369cd3677b1ae2688dbd75011a4c83a0f1fb' -or
  $trustedKioskApk.Count -ne 1 -or
  $trustedKioskApk[0].sha256 -cne
    '07306cc03d961fe046e6b5c822b4f28e89386ca62f0930fbe58733f0b7f2600e'
) {
  throw 'The native 2D launcher trust anchor no longer matches Rusty Kiosk v0.6.4.'
}
foreach ($token in @(
  'https://github.com/MesmerPrism/Rusty-Kiosk/releases/tag/v0.6.4',
  'https://github.com/MesmerPrism/Rusty-Kiosk/releases/download/v0.6.4/bundle-manifest.json',
  'e0fe76729adb13c247a45f9f45e5990ce6610a2859818dfd135a2b8304715fc2'
)) {
  if (-not $launcherTrustProvenance.Contains($token, [StringComparison]::Ordinal)) {
    throw "The native 2D launcher trust provenance is missing: $token"
  }
}
foreach ($token in @(
  'com.meta.spatial',
  'REQUEST_INSTALL_PACKAGES',
  'QUERY_ALL_PACKAGES'
)) {
  if ($launcherBuild.Contains($token, [StringComparison]::Ordinal)) {
    throw "The native 2D launcher build contains forbidden authority: $token"
  }
}
foreach ($token in @(
  'getPackageInfo(',
  'PackageManager.GET_SIGNING_CERTIFICATES',
  'getLaunchIntentForPackage(',
  'finishAndRemoveTask()',
  'https://mesmerprism.com/Meta-Quest-File-Manager/#kiosk',
  'https://github.com/MesmerPrism/Rusty-Kiosk/releases/latest'
)) {
  if (-not $launcherActivity.Contains($token, [StringComparison]::Ordinal)) {
    throw "The native 2D launcher trust/handoff path is missing: $token"
  }
}
foreach ($token in @(
  'PackageInstaller',
  'AccessibilityService',
  'startService(',
  'bindService(',
  'Runtime.getRuntime',
  'ProcessBuilder'
)) {
  if ($launcherActivity.Contains($token, [StringComparison]::Ordinal)) {
    throw "The native 2D launcher Activity contains forbidden authority: $token"
  }
}

$agentNotes = Get-Content -Raw -LiteralPath $agentNotesPath
$releaseVersionModule = Get-Content -Raw -LiteralPath $releaseVersionModulePath
$releaseStage = Get-Content -Raw -LiteralPath $releaseStagePath
$labsOwnerMetadataModule = Get-Content -Raw -LiteralPath $labsOwnerMetadataModulePath
$labsOwnerMetadataValidator = Get-Content -Raw -LiteralPath $labsOwnerMetadataValidatorPath
$labsReleaseReadbackModule = Get-Content -Raw -LiteralPath $labsReleaseReadbackModulePath
$labsReleaseWorkflow = Get-Content -Raw -LiteralPath $labsReleaseWorkflowPath
$stableReleaseWorkflow = Get-Content -Raw -LiteralPath $stableReleaseWorkflowPath
$ciWorkflow = Get-Content -Raw -LiteralPath $ciWorkflowPath
$labsLauncherCandidate = Get-Content -Raw -LiteralPath $labsLauncherCandidatePath
$releaseSignerPolicy = Get-Content -Raw -LiteralPath $releaseSignerPolicyPath
$appBuild = Get-Content -Raw -LiteralPath $appBuildPath
$setupHelperBuild = Get-Content -Raw -LiteralPath $setupHelperBuildPath
foreach ($contract in @(
  @{ Text = $releaseVersionModule; Token = 'alpha N must be 1..98'; Name = 'closed alpha version resolver' },
  @{ Text = $releaseVersionModule; Token = '$minor * 10000L'; Name = 'release version-code derivation' },
  @{ Text = $releaseVersionModule; Token = '$patch * 100L'; Name = 'release version-code derivation' },
  @{ Text = $releaseVersionModule; Token = 'else { 99L }'; Name = 'stable suffix reservation' },
  @{ Text = $appBuild; Token = 'requestedReleaseVersion ?: "0.6.5"'; Name = 'app stable fallback' },
  @{ Text = $appBuild; Token = 'rustyKioskReleaseVersion'; Name = 'app release version input' },
  @{ Text = $setupHelperBuild; Token = 'requestedReleaseVersion ?: "0.5.0"'; Name = 'helper stable fallback' },
  @{ Text = $setupHelperBuild; Token = 'rustyKioskReleaseVersion'; Name = 'helper release version input' },
  @{ Text = $releaseStage; Token = "'separate-coinstallable'"; Name = 'bundle identity mode' },
  @{ Text = $releaseStage; Token = 'Get-ApkIdentity'; Name = 'APK identity inspection' },
  @{ Text = $releaseStage; Token = 'source_tree = $SourceTree'; Name = 'source-tree binding' },
  @{ Text = $labsOwnerMetadataModule; Token = "'rusty.kiosk.labs_release_owner_metadata.v2'"; Name = 'Labs owner schema' },
  @{ Text = $labsOwnerMetadataModule; Token = "role = 'complete-product'"; Name = 'explicit complete-product authority' },
  @{ Text = $labsOwnerMetadataModule; Token = 'Assert-ExactProperties'; Name = 'closed Labs owner metadata shape' },
  @{ Text = $labsOwnerMetadataValidator; Token = 'Assert-RustyKioskLabsOwnerMetadata'; Name = 'dedicated Labs owner validator' },
  @{ Text = $labsReleaseWorkflow; Token = 'environment: android-labs-release'; Name = 'protected Labs environment' },
  @{ Text = $labsReleaseWorkflow; Token = '--prerelease'; Name = 'prerelease publication' },
  @{ Text = $labsReleaseWorkflow; Token = '--draft'; Name = 'draft-first Labs publication' },
  @{ Text = $labsReleaseWorkflow; Token = '$draftRelease = Assert-RustyKioskLabsReleaseReadback'; Name = 'pre-promotion Labs evidence' },
  @{ Text = $labsReleaseWorkflow; Token = '$liveRelease = Assert-RustyKioskLabsReleaseReadback'; Name = 'post-promotion Labs evidence' },
  @{ Text = $labsReleaseWorkflow; Token = "'rusty-kiosk-labs-owner-release.json'"; Name = 'exact Labs owner asset inventory' },
  @{ Text = $labsReleaseWorkflow; Token = 'Get-TagSnapshot'; Name = 'bounded pre/post tag and tree readback' },
  @{ Text = $labsReleaseReadbackModule; Token = 'ReleaseId = [int64]$Release.id'; Name = 'release-ID promotion binding' },
  @{ Text = $labsReleaseWorkflow; Token = 'gh api --paginate --slurp'; Name = 'authenticated draft enumeration' },
  @{ Text = $labsReleaseWorkflow; Token = 'releases/$($draftRelease.ReleaseId)'; Name = 'release-ID promotion route' },
  @{ Text = $labsReleaseWorkflow; Token = 'Published Labs tag route differs from the promoted release ID.'; Name = 'post-promotion tag-to-ID readback' },
  @{ Text = $labsReleaseReadbackModule; Token = 'untagged-[0-9a-f]{20}'; Name = 'GitHub draft download-route shape' },
  @{ Text = $labsReleaseReadbackModule; Token = '$Release.target_commitish -cne $SourceRevision'; Name = 'release target source binding' },
  @{ Text = $labsReleaseReadbackModule; Token = '$Release.html_url'; Name = 'release route owner binding' },
  @{ Text = $labsReleaseWorkflow; Token = '$env:INPUT_VERSION'; Name = 'untrusted dispatch input data binding' },
  @{ Text = $labsReleaseWorkflow; Token = '--untracked-files=all'; Name = 'signing checkout dirt closure' },
  @{ Text = $labsReleaseWorkflow; Token = 'refs/remotes/origin/main'; Name = 'release tag protected-main ancestry' },
  @{ Text = $labsReleaseWorkflow; Token = 'authenticated releases and drafts'; Name = 'same-tag draft absence closure' },
  @{ Text = $labsReleaseWorkflow; Token = 'preserve it for owner review'; Name = 'failed-draft evidence preservation' },
  @{ Text = $labsReleaseWorkflow; Token = 'Latest-release readback was malformed or selected the Labs tag.'; Name = 'not-latest readback' },
  @{ Text = $labsReleaseWorkflow; Token = '$PSNativeCommandUseErrorActionPreference = $false'; Name = 'Labs expected-404 native exit handling' },
  @{ Text = $labsReleaseWorkflow; Token = '$global:LASTEXITCODE = 0'; Name = 'Labs expected-404 step result reset' },
  @{ Text = $labsReleaseWorkflow; Token = 'Remove-Item Env:ORG_GRADLE_PROJECT_rustyKioskReleaseVersion'; Name = 'Labs build projection cleanup' },
  @{ Text = $labsReleaseWorkflow; Token = 'Remove-Item Env:ORG_GRADLE_PROJECT_rustyKioskProductChannel'; Name = 'Labs channel projection cleanup' },
  @{ Text = $labsReleaseWorkflow; Token = 'refs/tags/$($release.Tag)'; Name = 'exact alpha-maturity tag binding' },
  @{ Text = $labsReleaseWorkflow; Token = 'kiosk-release-signer-policy.v1.json'; Name = 'Labs signer policy' },
  @{ Text = $stableReleaseWorkflow; Token = "!contains(github.ref_name, '-')"; Name = 'Stable/Labs workflow isolation' },
  @{ Text = $stableReleaseWorkflow; Token = 'environment: android-stable-release'; Name = 'protected stable environment' },
  @{ Text = $stableReleaseWorkflow; Token = '$env:INPUT_VERSION'; Name = 'stable untrusted dispatch input data binding' },
  @{ Text = $stableReleaseWorkflow; Token = '--untracked-files=all'; Name = 'stable signing checkout dirt closure' },
  @{ Text = $stableReleaseWorkflow; Token = 'refs/remotes/origin/main'; Name = 'stable tag protected-main ancestry' },
  @{ Text = $stableReleaseWorkflow; Token = 'Remote stable tag'; Name = 'stable authoritative remote tag peel' },
  @{ Text = $stableReleaseWorkflow; Token = 'Could not positively prove'; Name = 'stable release absence proof' },
  @{ Text = $stableReleaseWorkflow; Token = 'authenticated stable releases and drafts'; Name = 'stable same-tag draft absence closure' },
  @{ Text = $stableReleaseWorkflow; Token = '$prePublicationTag = Get-TagSnapshot'; Name = 'stable pre-publication tag readback' },
  @{ Text = $stableReleaseWorkflow; Token = '$postPublicationTag = Get-TagSnapshot'; Name = 'stable post-publication tag readback' },
  @{ Text = $stableReleaseWorkflow; Token = 'Stable Git source identity drifted across publication.'; Name = 'stable tag and tree drift rejection' },
  @{ Text = $stableReleaseWorkflow; Token = '$PSNativeCommandUseErrorActionPreference = $false'; Name = 'stable expected-404 native exit handling' },
  @{ Text = $stableReleaseWorkflow; Token = '$global:LASTEXITCODE = 0'; Name = 'stable expected-404 step result reset' },
  @{ Text = $stableReleaseWorkflow; Token = 'Published stable asset readback failed'; Name = 'stable publication readback' },
  @{ Text = $stableReleaseWorkflow; Token = '$published.target_commitish -cne $env:RELEASE_SOURCE_REVISION'; Name = 'stable release source binding' },
  @{ Text = $stableReleaseWorkflow; Token = '$remote[0].browser_download_url -cne'; Name = 'stable exact asset download route' },
  @{ Text = $stableReleaseWorkflow; Token = 'kiosk-release-signer-policy.v1.json'; Name = 'stable signer policy' },
  @{ Text = $ciWorkflow; Token = 'actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1'; Name = 'pinned CI checkout action' },
  @{ Text = $ciWorkflow; Token = 'actions/setup-java@03ad4de0992f5dab5e18fcb136590ce7c4a0ac95'; Name = 'pinned CI Java action' },
  @{ Text = $ciWorkflow; Token = 'persist-credentials: false'; Name = 'credential-free CI checkout' },
  @{ Text = $ciWorkflow; Token = 'runs-on: windows-2025'; Name = 'bounded CI runner generation' },
  @{ Text = $ciWorkflow; Token = 'timeout-minutes: 45'; Name = 'bounded CI runtime' },
  @{ Text = $labsLauncherCandidate; Token = "distribution_track = 'meta-store-app'"; Name = 'Labs launcher Meta Store track' },
  @{ Text = $labsLauncherCandidate; Token = 'separate Rusty Kiosk Lab Launcher Store app'; Name = 'separate Labs Store identity' },
  @{ Text = $releaseSignerPolicy; Token = '423d20004c79dd140c692e31aa80369cd3677b1ae2688dbd75011a4c83a0f1fb'; Name = 'authorized signer pin' },
  @{ Text = $releaseSignerPolicy; Token = 'e0fe76729adb13c247a45f9f45e5990ce6610a2859818dfd135a2b8304715fc2'; Name = 'signer-policy provenance' },
  @{ Text = $agentNotes; Token = 'separate-coinstallable'; Name = 'agent Labs ownership' },
  @{ Text = $readme; Token = 'uninstall-labs-without-changing-stable'; Name = 'public Labs exit semantics' }
)) {
  if (-not $contract.Text.Contains($contract.Token, [StringComparison]::Ordinal)) {
    throw "The $($contract.Name) contract is missing: $($contract.Token)"
  }
}
& $labsReleaseReadbackTestPath
& $releaseWorkflowStructureTestPath
if ($labsLauncherCandidate.Contains(
    'meta-store-separate-app', [StringComparison]::Ordinal)) {
  throw 'The Labs launcher candidate conflates Store transport with app identity.'
}
if ($labsReleaseWorkflow -match '\$\{\{\s*inputs\.(signer|certificate)' -or
    $stableReleaseWorkflow -match '\$\{\{\s*inputs\.(signer|certificate)') {
  throw 'A workflow input must not authorize the production Kiosk signer.'
}
if ($labsReleaseWorkflow -match "'\$\{\{\s*(inputs\.version|github\.(ref|ref_name))\s*\}\}'" -or
    $stableReleaseWorkflow -match "'\$\{\{\s*(inputs\.version|github\.(ref|ref_name))\s*\}\}'") {
  throw 'Untrusted release trigger text must enter PowerShell only through step environment data.'
}
if ($labsReleaseWorkflow -match '(?m)^\s*cache:\s*gradle\s*$' -or
    $stableReleaseWorkflow -match '(?m)^\s*cache:\s*gradle\s*$') {
  throw 'Signing workflows must not restore a mutable shared Gradle cache.'
}

$publicFiles =
  Get-ChildItem -LiteralPath $repoRoot -Recurse -File |
    Where-Object {
      $_.FullName -notmatch '[\\/](\.git|\.gradle|\.kotlin|build|local-artifacts|artifacts)[\\/]'
    }
$privatePatterns = @(
  [Regex]::Escape(('S:' + '\Work' + '\')),
  [Regex]::Escape(('C:' + '\Users' + '\')),
  ('Viscere' + 'ality'),
  ('Study ' + '6'),
  ('34' + '87'),
  ('340' + 'Y')
)
foreach ($file in $publicFiles) {
  if ($file.Extension -in @('.jar', '.png', '.jpg', '.jpeg', '.gif', '.webp')) {
    continue
  }
  $content = Get-Content -Raw -LiteralPath $file.FullName -ErrorAction SilentlyContinue
  foreach ($pattern in $privatePatterns) {
    if ($content -match $pattern) {
      throw "Public-boundary pattern '$pattern' found in $($file.FullName)."
    }
  }
}

Push-Location $repoRoot
$priorLauncherDistribution = $env:RUSTY_KIOSK_LAUNCHER_DISTRIBUTION
try {
  foreach ($invalidDistribution in @('store', 'labsstore', 'business', 'Unknown', ' Store', '')) {
    $selectorRejected = $false
    try {
      & .\tools\Build-RustyKioskLauncherRelease.ps1 `
        -Distribution $invalidDistribution | Out-Null
    } catch {
      $selectorRejected =
        $_.Exception.Message -ceq 'Distribution must be exactly Store, LabsStore, or Business.'
    }
    if (-not $selectorRejected) {
      throw "The launcher release selector accepted '$invalidDistribution'."
    }
  }
  $env:RUSTY_KIOSK_LAUNCHER_DISTRIBUTION = 'Business'
  $conflictRejected = $false
  try {
    & .\tools\Build-RustyKioskLauncherRelease.ps1 -Distribution Store | Out-Null
  } catch {
    $conflictRejected =
      $_.Exception.Message -ceq
        'The ambient launcher distribution conflicts with the requested release identity.'
  }
  if (-not $conflictRejected) {
    throw 'The launcher release builder accepted a conflicting ambient identity.'
  }

  $env:RUSTY_KIOSK_LAUNCHER_DISTRIBUTION = 'Store'
  & pwsh -NoProfile -ExecutionPolicy Bypass -File .\tools\Test-RustyKioskCatalogV2Boundary.ps1
  if ($LASTEXITCODE -ne 0) { throw 'Encrypted catalogue summary boundary gate failed.' }
  & pwsh -NoProfile -ExecutionPolicy Bypass -File $appLaunchOptionsBoundaryTestPath
  if ($LASTEXITCODE -ne 0) {
    throw "App launch-options boundary gate failed with exit code $LASTEXITCODE."
  }
  & pwsh -NoProfile -ExecutionPolicy Bypass `
    -File .\tools\Test-RustyKioskPanelPreview.ps1
  if ($LASTEXITCODE -ne 0) {
    throw "Panel preview contract gate failed with exit code $LASTEXITCODE."
  }
  & pwsh -NoProfile -ExecutionPolicy Bypass -File .\tools\Test-RustyLauncherLiteSource.ps1
  if ($LASTEXITCODE -ne 0) { throw 'Launcher Lite source boundary gate failed.' }
  & .\gradlew.bat testDebugUnitTest lintDebug
  if ($LASTEXITCODE -ne 0) {
    throw "Gradle unit/lint gate failed with exit code $LASTEXITCODE."
  }
  & .\gradlew.bat `
    :app:processReleaseMainManifest `
    :launcher:processReleaseMainManifest `
    :launcher-lite:processReleaseMainManifest `
    :setup-helper:processReleaseMainManifest `
    --rerun-tasks
  if ($LASTEXITCODE -ne 0) {
    throw "Gradle release-manifest gate failed with exit code $LASTEXITCODE."
  }
  $releaseManifest =
    Get-ChildItem -Path .\app\build\intermediates -Recurse -Filter AndroidManifest.xml |
      Where-Object { $_.FullName -match '[\\/]release[\\/]' } |
      Select-Object -First 1
  if ($null -eq $releaseManifest) {
    throw 'The release-manifest gate did not produce a merged manifest.'
  }
  if ((Get-Content -Raw -LiteralPath $releaseManifest.FullName) -match
      'RustyKioskCliActivity|RustyKioskGuardCliReceiver') {
    throw 'A debug Rusty Kiosk CLI component leaked into the release manifest.'
  }
  $liteReleaseManifest = Get-ChildItem -Path .\launcher-lite\build\intermediates -Recurse -Filter AndroidManifest.xml |
    Where-Object { $_.FullName -match 'merged_manifest.*release' } |
    Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
  if ($null -eq $liteReleaseManifest) { throw 'Lite release manifest was not produced.' }
  & pwsh -NoProfile -ExecutionPolicy Bypass -File .\tools\Test-RustyLauncherLiteSource.ps1 -MergedManifestPath $liteReleaseManifest.FullName
  if ($LASTEXITCODE -ne 0) { throw 'Lite merged release manifest boundary failed.' }
  $launcherReleaseManifest =
    Get-ChildItem -Path .\launcher\build\intermediates -Recurse -Filter AndroidManifest.xml |
      Where-Object { $_.FullName -match '[\\/]release[\\/]' } |
      Select-Object -First 1
  if ($null -eq $launcherReleaseManifest) {
    throw 'The launcher release-manifest gate did not produce a merged manifest.'
  }
  $launcherReleaseText = Get-Content -Raw -LiteralPath $launcherReleaseManifest.FullName
  $launcherReleasePackage =
    [regex]::Match($launcherReleaseText, '<manifest[^>]+\bpackage="([^"]+)"').Groups[1].Value
  if ($launcherReleasePackage -cne 'io.github.mesmerprism.rustykiosk.launcher') {
    throw "The Store launcher merged to the wrong package: $launcherReleasePackage"
  }
  if ($launcherReleaseText -match
      '<uses-permission|<service|<provider|<receiver|QUERY_ALL_PACKAGES|com\.oculus\.intent\.category\.VR"') {
    throw 'Forbidden authority leaked into the native 2D launcher release manifest.'
  }
  $stableKioskReleaseText = Get-Content -Raw -LiteralPath $releaseManifest.FullName
  if ($stableKioskReleaseText -notmatch '<manifest[^>]+package="io\.github\.mesmerprism\.rustykiosk"' -or
      $stableKioskReleaseText -notmatch 'android:authorities="io\.github\.mesmerprism\.rustykiosk\.operator"' -or
      @([regex]::Matches(
          $stableKioskReleaseText,
          'android:authorities="io\.github\.mesmerprism\.rustykiosk\.foreground-signal"'
        )).Count -lt 2 -or
      $stableKioskReleaseText -match
        'android:authorities="io\.github\.mesmerprism\.rustykiosk\.labs\.foreground-signal"') {
    throw 'The default build no longer resolves the exact stable Kiosk identity.'
  }

  & .\gradlew.bat -PrustyKioskProductChannel=labs `
    :app:processReleaseMainManifest `
    :setup-helper:processReleaseMainManifest `
    --rerun-tasks
  if ($LASTEXITCODE -ne 0) {
    throw "Labs core release-manifest gate failed with exit code $LASTEXITCODE."
  }
  $labsKioskReleaseText = Get-Content -Raw -LiteralPath $releaseManifest.FullName
  $setupHelperReleaseManifest =
    Get-ChildItem -Path .\setup-helper\build\intermediates -Recurse -Filter AndroidManifest.xml |
      Where-Object { $_.FullName -match '[\\/]release[\\/]' } |
      Select-Object -First 1
  if ($null -eq $setupHelperReleaseManifest) {
    throw 'The Labs setup-helper release-manifest gate produced no manifest.'
  }
  $labsHelperReleaseText = Get-Content -Raw -LiteralPath $setupHelperReleaseManifest.FullName
  if ($labsKioskReleaseText -notmatch '<manifest[^>]+package="io\.github\.mesmerprism\.rustykiosk\.labs"' -or
      $labsKioskReleaseText -notmatch 'android:authorities="io\.github\.mesmerprism\.rustykiosk\.labs\.operator"' -or
      @([regex]::Matches(
          $labsKioskReleaseText,
          'android:authorities="io\.github\.mesmerprism\.rustykiosk\.labs\.foreground-signal"'
        )).Count -lt 2 -or
      $labsKioskReleaseText -match
        'android:authorities="io\.github\.mesmerprism\.rustykiosk\.foreground-signal"' -or
      $labsKioskReleaseText -notmatch 'io\.github\.mesmerprism\.rustykiosk\.labs\.permission\.SETUP_CONTROL' -or
      $labsHelperReleaseText -notmatch '<manifest[^>]+package="io\.github\.mesmerprism\.rustykiosk\.setuphelper\.labs"' -or
      $labsHelperReleaseText -notmatch 'io\.github\.mesmerprism\.rustykiosk\.labs\.permission\.SETUP_CONTROL' -or
      $labsHelperReleaseText -notmatch 'io\.github\.mesmerprism\.rustykiosk\.setuphelper\.labs\.action\.CONTROL') {
    throw 'The Labs core/helper identities are not isolated from stable.'
  }

  $env:RUSTY_KIOSK_LAUNCHER_DISTRIBUTION = 'LabsStore'
  & .\gradlew.bat :launcher:processReleaseMainManifest --rerun-tasks
  if ($LASTEXITCODE -ne 0) {
    throw "Labs launcher release-manifest gate failed with exit code $LASTEXITCODE."
  }
  $launcherLabsReleaseText = Get-Content -Raw -LiteralPath $launcherReleaseManifest.FullName
  $launcherLabsReleasePackage =
    [regex]::Match(
      $launcherLabsReleaseText,
      '<manifest[^>]+\bpackage="([^"]+)"'
    ).Groups[1].Value
  if ($launcherLabsReleasePackage -cne 'io.github.mesmerprism.rustykiosk.launcher.labstore' -or
      $launcherLabsReleaseText -notmatch 'io\.github\.mesmerprism\.rustykiosk\.labs') {
    throw 'The Labs launcher is not fixed to the Labs core identity.'
  }

  $env:RUSTY_KIOSK_LAUNCHER_DISTRIBUTION = 'Business'
  & .\gradlew.bat :launcher:processReleaseMainManifest --rerun-tasks
  if ($LASTEXITCODE -ne 0) {
    throw "Business launcher release-manifest gate failed with exit code $LASTEXITCODE."
  }
  $launcherBusinessReleaseText =
    Get-Content -Raw -LiteralPath $launcherReleaseManifest.FullName
  $launcherBusinessReleasePackage =
    [regex]::Match(
      $launcherBusinessReleaseText,
      '<manifest[^>]+\bpackage="([^"]+)"'
    ).Groups[1].Value
  if (
    $launcherBusinessReleasePackage -cne
      'io.github.mesmerprism.rustykiosk.launcher.business'
  ) {
    throw "The Business launcher merged to the wrong package: $launcherBusinessReleasePackage"
  }
  if ($launcherBusinessReleaseText -match
      '<uses-permission|<service|<provider|<receiver|QUERY_ALL_PACKAGES|com\.oculus\.intent\.category\.VR"') {
    throw 'Forbidden authority leaked into the Business launcher release manifest.'
  }

  if (-not $SkipAssemble) {
    & (Join-Path $PSScriptRoot 'Build-RustyKioskShellCompanion.ps1') -ProductChannel stable | Out-Host
    & (Join-Path $PSScriptRoot 'Build-RustyKioskShellCompanion.ps1') -ProductChannel labs | Out-Host
    $env:RUSTY_KIOSK_LAUNCHER_DISTRIBUTION = 'Store'
    & .\gradlew.bat :app:assembleDebug :launcher:assembleDebug :launcher-lite:assembleDebug :setup-helper:assembleDebug
    if ($LASTEXITCODE -ne 0) {
      throw "Gradle debug assembly failed with exit code $LASTEXITCODE."
    }
    & python (Join-Path $PSScriptRoot 'check_quest_visibility_apk.py') `
      (Join-Path $repoRoot 'app/build/outputs/apk/debug/app-debug.apk')
    if ($LASTEXITCODE -ne 0) { throw 'Quest visibility APK class-definition gate failed.' }
  }
  $exampleTasks = @('testDebugUnitTest', 'lintDebug')
  $exampleManifest = Get-Content -Raw -LiteralPath (
    Join-Path $repoRoot 'examples\quest-autoboot\src\main\AndroidManifest.xml')
  if ($exampleManifest -notmatch '(?s)<receiver\s+android:name="\.BootEvents"\s+android:exported="false"' -or
      $exampleManifest -notmatch '(?s)<receiver\s+android:name="\.RetryEvent"\s+android:exported="false"' -or
      $exampleManifest -notmatch '(?s)<provider\s+android:name="\.OperatorProvider"[^>]+android:permission="android\.permission\.DUMP"') {
    throw 'Standalone autoboot receiver/provider manifest boundary changed.'
  }
  if (-not $SkipAssemble) { $exampleTasks += 'assembleDebug' }
  & .\gradlew.bat -p examples/quest-autoboot @exampleTasks
  if ($LASTEXITCODE -ne 0) {
    throw "Standalone Quest autoboot example gate failed with exit code $LASTEXITCODE."
  }
  $statusAudioRoot = 'examples/quest-status-audio'
  $androidNamespace = 'http://schemas.android.com/apk/res/android'
  [xml]$statusAudioManifest = Get-Content -Raw -LiteralPath "$statusAudioRoot/src/main/AndroidManifest.xml"
  $examplePermissions = @($statusAudioManifest.SelectNodes('/manifest/uses-permission | /manifest/uses-permission-sdk-23') |
    ForEach-Object { $_.GetAttribute('name', $androidNamespace) })
  $approvedPermissions = @(
    'android.permission.ACCESS_NETWORK_STATE', 'android.permission.INTERNET',
    'android.permission.BLUETOOTH_ADVERTISE', 'android.permission.BLUETOOTH_CONNECT',
    'android.permission.FOREGROUND_SERVICE', 'android.permission.FOREGROUND_SERVICE_CONNECTED_DEVICE',
    'android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK', 'android.permission.POST_NOTIFICATIONS'
  )
  if (Compare-Object $approvedPermissions $examplePermissions -CaseSensitive) {
    throw 'Standalone status/audio permission scope changed.'
  }
  $exampleComponents = @($statusAudioManifest.SelectNodes('/manifest/application/activity | /manifest/application/activity-alias | /manifest/application/service | /manifest/application/receiver | /manifest/application/provider'))
  $exampleService = $statusAudioManifest.SelectSingleNode('/manifest/application/service')
  $exampleActivity = $statusAudioManifest.SelectSingleNode('/manifest/application/activity')
  if ($exampleComponents.Count -ne 2 -or $null -eq $exampleService -or $null -eq $exampleActivity -or
      $statusAudioManifest.DocumentElement.SelectSingleNode('application').GetAttribute('allowBackup', $androidNamespace) -cne 'false' -or
      $exampleActivity.GetAttribute('name', $androidNamespace) -cne '.CompanionActivity' -or
      $exampleActivity.GetAttribute('exported', $androidNamespace) -cne 'true' -or
      $exampleService.GetAttribute('name', $androidNamespace) -cne '.CompanionService' -or
      $exampleService.GetAttribute('exported', $androidNamespace) -cne 'false' -or
      $exampleService.GetAttribute('foregroundServiceType', $androidNamespace) -cne 'connectedDevice|mediaPlayback') {
    throw 'Standalone status/audio component scope changed.'
  }
  [xml]$statusAudioDebugManifest = Get-Content -Raw -LiteralPath "$statusAudioRoot/src/debug/AndroidManifest.xml"
  $debugComponents = @($statusAudioDebugManifest.SelectNodes('/manifest/application/*'))
  $debugProvider = $statusAudioDebugManifest.SelectSingleNode('/manifest/application/provider')
  if ($debugComponents.Count -ne 1 -or $null -eq $debugProvider -or
      $debugProvider.GetAttribute('permission', $androidNamespace) -cne 'android.permission.DUMP' -or
      $debugProvider.GetAttribute('exported', $androidNamespace) -cne 'true' -or
      $statusAudioDebugManifest.SelectNodes('/manifest/uses-permission').Count -ne 0) {
    throw 'Standalone status/audio debug operator scope changed.'
  }
  & python -B -m unittest discover -s "$statusAudioRoot/tools"
  if ($LASTEXITCODE -ne 0) { throw 'Standalone status/audio CLI checks failed.' }
  & node --test "$statusAudioRoot/tools/companion_smoke.test.mjs"
  if ($LASTEXITCODE -ne 0) { throw 'Standalone status/audio smoke runner checks failed.' }
  $statusAudioBrowserTests = @(Get-ChildItem -LiteralPath "$statusAudioRoot/browser/test" -Filter '*.test.js' -File |
    Select-Object -ExpandProperty FullName)
  if ($statusAudioBrowserTests.Count -eq 0) { throw 'Standalone status/audio browser tests are missing.' }
  & node --test @statusAudioBrowserTests
  if ($LASTEXITCODE -ne 0) { throw 'Standalone status/audio browser checks failed.' }
  & .\gradlew.bat -p $statusAudioRoot @exampleTasks
  if ($LASTEXITCODE -ne 0) { throw "Standalone status/audio Android gate failed with exit code $LASTEXITCODE." }
  $micProbeRoot = 'examples/quest-microphone-probe'
  $wifiStatusRoot = 'examples/quest-wifi-direct-status'
  $wifiGroupRoot = "$wifiStatusRoot/group-test"
  $wifiPermissions = @('android.permission.ACCESS_WIFI_STATE', 'android.permission.CHANGE_WIFI_STATE',
    'android.permission.NEARBY_WIFI_DEVICES')
  $diagnostics = @(
    @{ Root = $micProbeRoot
       Permissions = @('android.permission.RECORD_AUDIO', 'android.permission.POST_NOTIFICATIONS',
         'android.permission.FOREGROUND_SERVICE', 'android.permission.FOREGROUND_SERVICE_MICROPHONE')
       Components = @('activity|.ProbeActivity|true||', 'service|.ProbeService|false||microphone') },
    @{ Root = $wifiStatusRoot
       Permissions = $wifiPermissions
       Components = @('activity|.StatusActivity|true||') },
    @{ Root = $wifiGroupRoot
       Permissions = $wifiPermissions
       Components = @('activity|.GroupActivity|true|android.permission.DUMP|') }
  )
  foreach ($diagnostic in $diagnostics) {
    $diagnosticRoot = $diagnostic.Root
    [xml]$diagnosticManifest = Get-Content -Raw -LiteralPath "$diagnosticRoot/src/main/AndroidManifest.xml"
    $diagnosticPermissions = @($diagnosticManifest.SelectNodes('/manifest/uses-permission | /manifest/uses-permission-sdk-23') |
      ForEach-Object { $_.GetAttribute('name', $androidNamespace) })
    $diagnosticComponents = @($diagnosticManifest.SelectNodes('/manifest/application/*[not(self::meta-data)]') |
      ForEach-Object {
        '{0}|{1}|{2}|{3}|{4}' -f $_.LocalName, $_.GetAttribute('name', $androidNamespace),
          $_.GetAttribute('exported', $androidNamespace), $_.GetAttribute('permission', $androidNamespace),
          $_.GetAttribute('foregroundServiceType', $androidNamespace)
      })
    if ($diagnosticManifest.DocumentElement.SelectSingleNode('application').GetAttribute('allowBackup', $androidNamespace) -cne 'false' -or
        (Compare-Object $diagnostic.Permissions $diagnosticPermissions -CaseSensitive) -or
        (Compare-Object $diagnostic.Components $diagnosticComponents -CaseSensitive)) {
      throw "Standalone diagnostic manifest scope changed for $diagnosticRoot."
    }
    $diagnosticBuild = Get-Content -Raw -LiteralPath "$diagnosticRoot/build.gradle.kts"
    if ($diagnosticBuild -notmatch 'beforeVariants\(selector\(\)\.withBuildType\("release"\)\)\s*\{\s*it\.enable\s*=\s*false\s*\}') {
      throw "Standalone diagnostic release variant must stay disabled for $diagnosticRoot."
    }
    & .\gradlew.bat -p $diagnosticRoot @exampleTasks
    if ($LASTEXITCODE -ne 0) {
      throw "Standalone diagnostic gate failed for $diagnosticRoot with exit code $LASTEXITCODE."
    }
  }
  [xml]$micDebugManifest = Get-Content -Raw -LiteralPath "$micProbeRoot/src/debug/AndroidManifest.xml"
  $micDebugProvider = $micDebugManifest.SelectSingleNode('/manifest/application/provider')
  if ($micDebugManifest.SelectNodes('/manifest/application/*').Count -ne 1 -or $null -eq $micDebugProvider -or
      $micDebugProvider.GetAttribute('permission', $androidNamespace) -cne 'android.permission.DUMP' -or
      $micDebugProvider.GetAttribute('exported', $androidNamespace) -cne 'true' -or
      $micDebugManifest.SelectNodes('/manifest/uses-permission | /manifest/uses-permission-sdk-23').Count -ne 0) {
    throw 'Standalone microphone debug operator scope changed.'
  }
  & python -B -m unittest discover -s $micProbeRoot
  if ($LASTEXITCODE -ne 0) { throw 'Standalone microphone host CLI checks failed.' }
  & python -B -m unittest discover -s $wifiGroupRoot
  if ($LASTEXITCODE -ne 0) { throw 'Standalone Wi-Fi Direct group runner checks failed.' }
  if ($IncludeKeywordProbe) {
    & python -B "$micProbeRoot/tools/prepare_keyword_assets.py"
    if ($LASTEXITCODE -ne 0) { throw 'Pinned keyword probe inputs could not be staged.' }
    & .\gradlew.bat -p $micProbeRoot -PkioskKeywordProbe=true @exampleTasks
    if ($LASTEXITCODE -ne 0) { throw "Standalone keyword probe gate failed with exit code $LASTEXITCODE." }
  }
  & node --test examples/quest-recovery-status/recovery-status.test.cjs examples/quest-recovery-status/build-recovery-report.test.cjs
  if ($LASTEXITCODE -ne 0) { throw 'Standalone recovery status panel checks failed.' }
  git diff --check
  if ($LASTEXITCODE -ne 0) {
    throw 'git diff --check failed.'
  }
} finally {
  $env:RUSTY_KIOSK_LAUNCHER_DISTRIBUTION = $priorLauncherDistribution
  Pop-Location
}

Write-Output 'Rusty Kiosk repository checks passed.'
