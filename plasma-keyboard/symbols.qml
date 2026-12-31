// Based on Plasma Keyboard's stock layout. Copyright (C) 2021 The Qt Company Ltd.
// SPDX-License-Identifier: LicenseRef-Qt-Commercial OR GPL-3.0-only
// Gboard-style symbols pages

import QtQuick
import QtQuick.Layouts
import QtQuick.VirtualKeyboard
import QtQuick.VirtualKeyboard.Components

KeyboardLayoutLoader {
    property bool secondPage
    onVisibleChanged: if (!visible) secondPage = false
    sourceComponent: secondPage ? page2 : page1
    Component {
        id: page1
        KeyboardLayout {
            keyWeight: 160
            readonly property real normalKeyWidth: normalKey.width
            readonly property real functionKeyWidth: mapFromItem(normalKey, normalKey.width / 2, 0).x
            KeyboardRow {
                Key {
                    key: 0x0031
                    text: "1"
                }
                Key {
                    id: normalKey
                    key: 0x0032
                    text: "2"
                }
                Key {
                    key: 0x0033
                    text: "3"
                }
                Key {
                    key: 0x0034
                    text: "4"
                }
                Key {
                    key: 0x0035
                    text: "5"
                }
                Key {
                    key: 0x0036
                    text: "6"
                }
                Key {
                    key: 0x0037
                    text: "7"
                }
                Key {
                    key: 0x0038
                    text: "8"
                }
                Key {
                    key: 0x0039
                    text: "9"
                }
                Key {
                    key: 0x0030
                    text: "0"
                }
            }
            KeyboardRow {
                Key {
                    key: 0x0040
                    text: "@"
                }
                Key {
                    key: 0x0023
                    text: "#"
                }
                Key {
                    key: 0x0024
                    text: "$"
                }
                Key {
                    key: 0x005F
                    text: "_"
                }
                Key {
                    key: 0x0026
                    text: "&"
                }
                Key {
                    key: 0x002D
                    text: "-"
                }
                Key {
                    key: 0x002B
                    text: "+"
                }
                Key {
                    key: 0x0028
                    text: "("
                }
                Key {
                    key: 0x0029
                    text: ")"
                }
                Key {
                    key: 0x002F
                    text: "/"
                }
            }
            KeyboardRow {
                Key {
                    displayText: "=\\<"
                    functionKey: true
                    weight: functionKeyWidth
                    Layout.fillWidth: false
                    onClicked: secondPage = !secondPage
                    highlighted: true
                }
                Key {
                    key: 0x002A
                    text: "*"
                }
                Key {
                    key: 0x0022
                    text: "\""
                }
                Key {
                    key: 0x0027
                    text: "'"
                }
                Key {
                    key: 0x003A
                    text: ":"
                }
                Key {
                    key: 0x003B
                    text: ";"
                }
                Key {
                    key: 0x0021
                    text: "!"
                }
                Key {
                    key: 0x003F
                    text: "?"
                }
                BackspaceKey {
                    weight: functionKeyWidth
                    Layout.fillWidth: false
                }
            }
            KeyboardRow {
                SymbolModeKey {
                    weight: functionKeyWidth
                    Layout.fillWidth: false
                    displayText: "ABC"
                }
                Key {
                    key: 0x002C
                    text: ","
                    weight: normalKeyWidth
                    Layout.fillWidth: false
                    highlighted: true
                }
                HideKeyboardKey {
                    weight: normalKeyWidth
                    Layout.fillWidth: false
                }
                SpaceKey {
                }
                Key {
                    key: 0x002E
                    text: "."
                    weight: normalKeyWidth
                    Layout.fillWidth: false
                    highlighted: true
                }
                EnterKey {
                    weight: functionKeyWidth
                    Layout.fillWidth: false
                }
            }
        }
    }
    Component {
        id: page2
        KeyboardLayout {
            keyWeight: 160
            readonly property real normalKeyWidth: normalKey.width
            readonly property real functionKeyWidth: mapFromItem(normalKey, normalKey.width / 2, 0).x
            KeyboardRow {
                Key {
                    key: 0x007E
                    text: "~"
                }
                Key {
                    id: normalKey
                    key: 0x0060
                    text: "`"
                }
                Key {
                    key: 0x007C
                    text: "|"
                }
                Key {
                    key: 0x2022
                    text: "•"
                }
                Key {
                    key: 0x221A
                    text: "√"
                }
                Key {
                    key: 0x03C0
                    text: "π"
                }
                Key {
                    key: 0x00F7
                    text: "÷"
                }
                Key {
                    key: 0x00D7
                    text: "×"
                }
                Key {
                    key: 0x00A7
                    text: "§"
                }
                Key {
                    key: 0x2206
                    text: "∆"
                }
            }
            KeyboardRow {
                Key {
                    key: 0x00A3
                    text: "£"
                }
                Key {
                    key: 0x00A2
                    text: "¢"
                }
                Key {
                    key: 0x20AC
                    text: "€"
                }
                Key {
                    key: 0x00A5
                    text: "¥"
                }
                Key {
                    key: 0x005E
                    text: "^"
                }
                Key {
                    key: 0x00B0
                    text: "°"
                }
                Key {
                    key: 0x003D
                    text: "="
                }
                Key {
                    key: 0x007B
                    text: "{"
                }
                Key {
                    key: 0x007D
                    text: "}"
                }
                Key {
                    key: 0x005C
                    text: "\\"
                }
            }
            KeyboardRow {
                Key {
                    displayText: "?123"
                    functionKey: true
                    weight: functionKeyWidth
                    Layout.fillWidth: false
                    onClicked: secondPage = !secondPage
                    highlighted: true
                }
                Key {
                    key: 0x0025
                    text: "%"
                }
                Key {
                    key: 0x00A9
                    text: "©"
                }
                Key {
                    key: 0x00AE
                    text: "®"
                }
                Key {
                    key: 0x2122
                    text: "™"
                }
                Key {
                    key: 0x2713
                    text: "✓"
                }
                Key {
                    key: 0x005B
                    text: "["
                }
                Key {
                    key: 0x005D
                    text: "]"
                }
                BackspaceKey {
                    weight: functionKeyWidth
                    Layout.fillWidth: false
                }
            }
            KeyboardRow {
                SymbolModeKey {
                    weight: functionKeyWidth
                    Layout.fillWidth: false
                    displayText: "ABC"
                }
                Key {
                    key: 0x003C
                    text: "<"
                    weight: normalKeyWidth
                    Layout.fillWidth: false
                    highlighted: true
                }
                HideKeyboardKey {
                    weight: normalKeyWidth
                    Layout.fillWidth: false
                }
                SpaceKey {
                }
                Key {
                    key: 0x003E
                    text: ">"
                    weight: normalKeyWidth
                    Layout.fillWidth: false
                    highlighted: true
                }
                EnterKey {
                    weight: functionKeyWidth
                    Layout.fillWidth: false
                }
            }
        }
    }
}
