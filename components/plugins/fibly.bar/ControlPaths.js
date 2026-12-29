function paths(name) {
    switch (name) {
        case "Tailscale": return ["M3 12 H21 M12 5 V19","M3 11.8 V12.2 M12 11.8 V12.2 M21 11.8 V12.2 M12 4.8 V5.2 M12 18.8 V19.2"]
        case "StayAwake": return ["M3 9 H17 V15 Q17 21 10 21 Q3 21 3 15 Z M17 10 H18 A3.5 3.5 0 0 1 18 17 H17","M7 6 C9 4 5 3 7 1 M12 6 C14 4 10 3 12 1"]
        case "Dnd": return ["M5 8.5 L4.8 12.5 L2.9 16 Q2.3 17 4 17 H14 M8.9 4.8 Q12 2.3 15.6 5 Q19 7.4 19 12.4 M10 20 Q12 22 14 20","M3 3 L21 21"]
        case "NightLight": return ["M18.6 16.2 A9.1 9.1 0 0 1 8.3 4 A9.1 9.1 0 1 0 18.6 16.2 Z","M17 2 Q17 6 21 6 Q17 6 17 10 Q17 6 13 6 Q17 6 17 2 Z"]
        case "Reminder": return ["M21 12 A9 9 0 1 1 3 12 A9 9 0 1 1 21 12 Z","M12 7.5 V12 L15 14 M3 3 L1.5 5 M21 3 L22.5 5"]
        case "ScreenRecording": return ["M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z","M16.3 12 A4.3 4.3 0 1 1 7.7 12 A4.3 4.3 0 1 1 16.3 12 Z"]
        case "PasswordlessSudo": return ["M12 2 L21 5 V11 Q20 18 12 22 Q4 18 3 11 V5 Z","M8 9 L11 12 L8 15 M13 15 H16"]
        case "PasswordlessLogin": return ["M6 10 H18 Q20 10 20 12 V19 Q20 21 18 21 H6 Q4 21 4 19 V12 Q4 10 6 10 Z M7 10 V7 A5 5 0 0 1 17 7","M12 14 V17"]
        case "RemoteSession": return ["M9 17 H4 Q2 17 2 15 V5 Q2 3 4 3 H20 Q22 3 22 5 V10","M12 12 L21 15 L17 17 L15 21 Z"]
        default: return null
    }
}
