import SwiftUI

enum Spacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 20
    static let xxl: CGFloat = 24
    static let xxxl: CGFloat = 32
}

// Color values follow the light and dark modes in Figma:
// https://www.figma.com/design/SsCRvyffQHCLfzo4nB5rfF/Loop?node-id=456-2619
// Palette colors stay fixed; semantic assets resolve automatically for the current appearance.
// Existing Neutral asset names correspond to Figma Gray shades.
extension ShapeStyle where Self == Color {
    static var brand: Color { Color("LoopSemantic-Accent-Default") }
    static var danger: Color { Color("LoopSemantic-Status-Danger-Text") }
    static var backgroundPrimary: Color { Color("LoopSemantic-Background-Primary") }
    static var backgroundSecondary: Color { Color("LoopSemantic-Background-Secondary") }
    static var surfacePrimary: Color { Color("LoopSemantic-Surface-Primary") }
    static var foregroundPrimary: Color { Color("LoopSemantic-Foreground-Primary") }
    static var foregroundInverse: Color { Color("LoopSemantic-Foreground-Inverse") }
    static var border: Color { Color("LoopSemantic-Border-Default") }
    static var textSecondary: Color { Color("LoopSemantic-Text-Secondary") }
    static var textPrimary: Color { Color("LoopSemantic-Text-Primary") }
    static var surfaceElevated: Color { Color("LoopSemantic-Surface-Elevated") }
    static var surfaceSheet: Color { Color("LoopSemantic-Surface-Sheet") }
    static var surfaceInput: Color { Color("LoopSemantic-Surface-Input") }
    static var surfacePressed: Color { Color("LoopSemantic-Surface-Pressed") }
    static var textTertiary: Color { Color("LoopSemantic-Text-Tertiary") }
    static var textDisabled: Color { Color("LoopSemantic-Text-Disabled") }
    static var textInverse: Color { Color("LoopSemantic-Text-Inverse") }
    static var textAccent: Color { Color("LoopSemantic-Text-Accent") }
    static var textOnAccent: Color { Color("LoopSemantic-Text-On-Accent") }
    static var iconPrimary: Color { Color("LoopSemantic-Icon-Primary") }
    static var iconSecondary: Color { Color("LoopSemantic-Icon-Secondary") }
    static var iconAccent: Color { Color("LoopSemantic-Icon-Accent") }
    static var borderSubtle: Color { Color("LoopSemantic-Border-Subtle") }
    static var borderStrong: Color { Color("LoopSemantic-Border-Strong") }
    static var borderFocus: Color { Color("LoopSemantic-Border-Focus") }
    static var accentPressed: Color { Color("LoopSemantic-Accent-Pressed") }
    static var accentSubtle: Color { Color("LoopSemantic-Accent-Subtle") }
    static var accentOnSubtle: Color { Color("LoopSemantic-Accent-On-Subtle") }
    static var statusSuccessFill: Color { Color("LoopSemantic-Status-Success-Fill") }
    static var statusSuccessText: Color { Color("LoopSemantic-Status-Success-Text") }
    static var statusSuccessSubtle: Color { Color("LoopSemantic-Status-Success-Subtle") }
    static var statusWarningFill: Color { Color("LoopSemantic-Status-Warning-Fill") }
    static var statusWarningText: Color { Color("LoopSemantic-Status-Warning-Text") }
    static var statusWarningSubtle: Color { Color("LoopSemantic-Status-Warning-Subtle") }
    static var statusDangerFill: Color { Color("LoopSemantic-Status-Danger-Fill") }
    static var statusDangerSubtle: Color { Color("LoopSemantic-Status-Danger-Subtle") }
    static var statusInfoFill: Color { Color("LoopSemantic-Status-Info-Fill") }
    static var statusInfoText: Color { Color("LoopSemantic-Status-Info-Text") }
    static var statusInfoSubtle: Color { Color("LoopSemantic-Status-Info-Subtle") }
    static var buttonPrimaryFill: Color { Color("LoopSemantic-Button-Primary-Tint") }
    static var buttonPrimaryPressed: Color { Color("LoopSemantic-Button-Primary-Pressed") }
    static var buttonPrimaryLabel: Color { Color("LoopSemantic-Button-Primary-Foreground") }
    static var buttonSecondaryFill: Color { Color("LoopSemantic-Button-Secondary-Tint") }
    static var buttonSecondaryPressed: Color { Color("LoopSemantic-Button-Secondary-Pressed") }
    static var buttonSecondaryLabel: Color { Color("LoopSemantic-Button-Secondary-Foreground") }
    static var buttonGhostPressed: Color { Color("LoopSemantic-Button-Ghost-Pressed") }
    static var buttonGhostLabel: Color { Color("LoopSemantic-Button-Ghost-Foreground") }
    static var buttonDestructiveFill: Color { Color("LoopSemantic-Button-Danger-Tint") }
    static var buttonDestructivePressed: Color { Color("LoopSemantic-Button-Destructive-Pressed") }
    static var buttonDestructiveLabel: Color { Color("LoopSemantic-Button-Danger-Foreground") }
    static var buttonDisabledFill: Color { Color("LoopSemantic-Button-Disabled-Tint") }
    static var buttonDisabledLabel: Color { Color("LoopSemantic-Button-Disabled-Foreground") }
    static var chartLine: Color { Color("LoopSemantic-Chart-Line") }
    static var chartFill: Color { Color("LoopSemantic-Chart-Fill") }
    static var chartTrack: Color { Color("LoopSemantic-Chart-Track") }
    static var chartGrid: Color { Color("LoopSemantic-Chart-Grid") }
    static var controlSwitchOn: Color { Color("LoopSemantic-Control-Switch-On") }
    static var controlSwitchOff: Color { Color("LoopSemantic-Control-Switch-Off") }
    static var selectionFill: Color { Color("LoopSemantic-Selection-Fill") }
    static var selectionLabel: Color { Color("LoopSemantic-Selection-Label") }
    static var selectionDetail: Color { Color("LoopSemantic-Selection-Detail") }
    static var selectionSelectedFill: Color { Color("LoopSemantic-Selection-Selected-Fill") }
    static var selectionSelectedLabel: Color { Color("LoopSemantic-Selection-Selected-Label") }
    static var selectionSelectedDetail: Color { Color("LoopSemantic-Selection-Selected-Detail") }
    static var taskBackground: Color { Color("LoopSemantic-Task-Background") }
    static var taskSurface: Color { Color("LoopSemantic-Task-Surface") }
    static var taskText: Color { Color("LoopSemantic-Task-Text") }
}
