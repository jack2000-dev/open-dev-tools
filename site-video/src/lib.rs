use fframes::{
    AudioMap, Color, Duration, FFramesContext, Frame, Svgr, Transform, Video,
    animation::Easing, include_media_dir,
};

include_media_dir!(pub struct DemoMedia, "media");

pub const WIDTH: usize = 1600;
pub const HEIGHT: usize = 960;
pub const FPS: usize = 30;

const SANS: &str = "SF Pro";
const MONO: &str = "SF Mono";

pub struct OdtDemoVideo<'a> {
    pub media: &'a DemoMedia,
}

impl std::fmt::Debug for OdtDemoVideo<'_> {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("OdtDemoVideo").finish()
    }
}

impl Video for OdtDemoVideo<'_> {
    const FPS: usize = FPS;
    const WIDTH: usize = WIDTH;
    const HEIGHT: usize = HEIGHT;
    const BACKGROUND_COLOR: Color = Color::hex("#08090d");

    fn duration(&self) -> Duration<'_> {
        Duration::Seconds(26.0)
    }

    fn audio(&self) -> AudioMap<'_> {
        AudioMap::none()
    }

    fn render_frame<'a>(&'a self, frame: Frame, _ctx: &FFramesContext<'a, '_>) -> Svgr<'a> {
        let t = frame.seconds();
        let spring = Easing::Spring {
            mass: 1.0,
            stiffness: 185.0,
            damping: 22.0,
        };

        let drift_x = frame.animate(&fframes::timeline!(
            at 0.0 => 13.0, animate 0.0_f32 => 160.0, Easing::EaseInOut,
            at 13.0 => 26.0, animate 160.0_f32 => 0.0, Easing::EaseInOut,
        ));
        let pulse = 0.65 + 0.35 * (t * 3.4).sin().abs();

        // Overall seamless loop fade
        let loop_alpha = frame.animate(&fframes::timeline!(
            at 0.0 => 0.35, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 25.4 => 26.0, animate 1.0_f32 => 0.0, Easing::EaseIn,
        ));

        // ==================== ACT 1 (0.0s .. 3.5s): BUILT WITH BLOOD ====================
        let intro_alpha = frame.animate(&fframes::timeline!(
            at 0.0 => 0.4, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 3.0 => 3.45, animate 1.0_f32 => 0.0, Easing::EaseInOut,
        ));
        let intro_y = frame.animate(&fframes::timeline!(
            at 0.05, animate 24.0_f32 => 0.0, spring,
        ));
        let intro_pills_a = frame.animate(&fframes::timeline!(
            at 0.45 => 0.85, animate 0.0_f32 => 1.0, Easing::EaseOut,
        ));

        // ==================== WINDOW VISIBILITY (3.35s .. 22.85s) ====================
        let win_alpha = frame.animate(&fframes::timeline!(
            at 3.35 => 3.75, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 22.45 => 22.85, animate 1.0_f32 => 0.0, Easing::EaseInOut,
        ));
        let win_enter_scale = frame.animate(&fframes::timeline!(
            at 3.35, animate 0.94_f32 => 1.0, spring,
        ));

        // ==================== DYNAMIC 2D CAMERA (Deliberate Zooms & Calm Holds) ====================
        // Default center = (800, 480), zoom = 1.0
        let cam_zoom = frame.animate(&fframes::timeline!(
            // 3.75..4.75: full 1.0s calm orientation hold on full window
            at 4.75 => 5.35, animate 1.0_f32 => 1.16, Easing::EaseInOut,   // Act 2: Zoom onto Connection String (OUTPUT clears y=806)
            at 8.55 => 9.10, animate 1.16_f32 => 1.02, Easing::EaseInOut,  // Act 3: Pull back for Light/Dark + Mask
            at 14.20 => 14.85, animate 1.02_f32 => 1.62, Easing::EaseInOut,// Act 4: Deep zoom into 0 INET sockets (settles before click)
            at 18.45 => 19.05, animate 1.62_f32 => 1.04, Easing::EaseInOut,// Act 5: Glide into Secret Scrubber (table clears y=806)
            at 22.15 => 22.65, animate 1.04_f32 => 1.0, Easing::EaseInOut, // Pull out before Finale
        )) * win_enter_scale;

        let cam_x = frame.animate(&fframes::timeline!(
            at 4.75 => 5.35, animate 800.0_f32 => 910.0, Easing::EaseInOut,
            at 8.55 => 9.10, animate 910.0_f32 => 800.0, Easing::EaseInOut,
            at 14.20 => 14.85, animate 800.0_f32 => 520.0, Easing::EaseInOut,
            at 18.45 => 19.05, animate 520.0_f32 => 910.0, Easing::EaseInOut,
            at 22.15 => 22.65, animate 910.0_f32 => 800.0, Easing::EaseInOut,
        ));

        let cam_y = frame.animate(&fframes::timeline!(
            at 4.75 => 5.35, animate 480.0_f32 => 495.0, Easing::EaseInOut,
            at 8.55 => 9.10, animate 495.0_f32 => 495.0, Easing::EaseInOut,
            at 14.20 => 14.85, animate 495.0_f32 => 685.0, Easing::EaseInOut,
            at 18.45 => 19.05, animate 685.0_f32 => 505.0, Easing::EaseInOut,
            at 22.15 => 22.65, animate 505.0_f32 => 480.0, Easing::EaseInOut,
        ));

        // ==================== LIVE UI STATE TRANSITIONS ====================
        // Act 2: Auto-Fix clicked at 6.70s -> flips red issues to green Valid & encodes INPUT
        let is_autofixed = t >= 6.70 && t < 8.60;
        // Act 3: Appearance clicked at 10.05s -> Light Mode (10.05s .. 14.15s)
        let is_light = t >= 10.05 && t < 14.15;
        // Act 3: Mask Mode toggled ON via ⌘⇧M at 11.60s .. 14.15s
        let mask_on = t >= 11.60 && t < 14.15;
        // Act 5: Secret Scrubber active at 18.70s .. 22.85s
        let active_is_scrubber = t >= 18.70;

        let s_conn_alpha = frame.animate(&fframes::timeline!(
            at 3.35 => 3.70, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 18.55 => 18.85, animate 1.0_f32 => 0.0, Easing::EaseInOut,
        ));
        let s_scrub_alpha = frame.animate(&fframes::timeline!(
            at 18.70 => 19.10, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 22.45 => 22.85, animate 1.0_f32 => 0.0, Easing::EaseInOut,
        ));
        let scrub_badges_a = frame.animate(&fframes::timeline!(
            at 19.20 => 19.75, animate 0.0_f32 => 1.0, Easing::EaseOut,
        ));

        // Act 4: Network Traffic Monitor Popover (opens after camera settles & cursor clicks at 15.18s)
        let net_pop_a = frame.animate(&fframes::timeline!(
            at 15.18 => 15.50, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 18.25 => 18.55, animate 1.0_f32 => 0.0, Easing::EaseIn,
        ));
        let net_pop_y = frame.animate(&fframes::timeline!(
            at 15.18, animate 16.0_f32 => 0.0, spring,
        ));

        // ==================== SIMULATED MACOS CURSOR & CLICK RIPPLES ====================
        // Appears cleanly right before each click on a settled camera, glides smoothly, clicks, fades out
        let cursor_a = frame.animate(&fframes::timeline!(
            // Click 1: Auto-Fix (x=1432, y=249) at 6.70s
            at 5.65 => 5.90, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 7.15 => 7.45, animate 1.0_f32 => 0.0, Easing::EaseIn,
            // Click 2: Appearance toggle (x=1370, y=85) at 10.05s
            at 9.25 => 9.45, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 10.45 => 10.75, animate 1.0_f32 => 0.0, Easing::EaseIn,
            // Click 3: 0 INET sockets bar (x=190, y=870) at 15.15s (after camera Move 3 settles at 14.85s)
            at 14.65 => 14.85, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 15.55 => 15.85, animate 1.0_f32 => 0.0, Easing::EaseIn,
        ));
        let cursor_x = frame.animate(&fframes::timeline!(
            at 5.65 => 6.55, animate 1040.0_f32 => 1432.0, Easing::EaseInOut,
            at 9.25 => 9.95, animate 1160.0_f32 => 1370.0, Easing::EaseInOut,
            at 14.65 => 15.10, animate 480.0_f32 => 190.0, Easing::EaseInOut,
        ));
        let cursor_y = frame.animate(&fframes::timeline!(
            at 5.65 => 6.55, animate 460.0_f32 => 249.0, Easing::EaseInOut,
            at 9.25 => 9.95, animate 240.0_f32 => 85.0, Easing::EaseInOut,
            at 14.65 => 15.10, animate 660.0_f32 => 870.0, Easing::EaseInOut,
        ));
        let click1_r = frame.animate(&fframes::timeline!(
            at 6.65 => 7.10, animate 6.0_f32 => 36.0, Easing::EaseOut,
        ));
        let click1_a = frame.animate(&fframes::timeline!(
            at 6.65 => 6.72, animate 0.0_f32 => 0.85, Easing::EaseOut,
            at 6.72 => 7.10, animate 0.85_f32 => 0.0, Easing::EaseOut,
        ));
        let click2_r = frame.animate(&fframes::timeline!(
            at 10.00 => 10.45, animate 6.0_f32 => 34.0, Easing::EaseOut,
        ));
        let click2_a = frame.animate(&fframes::timeline!(
            at 10.00 => 10.07, animate 0.0_f32 => 0.85, Easing::EaseOut,
            at 10.07 => 10.45, animate 0.85_f32 => 0.0, Easing::EaseOut,
        ));
        let click3_r = frame.animate(&fframes::timeline!(
            at 15.12 => 15.55, animate 6.0_f32 => 34.0, Easing::EaseOut,
        ));
        let click3_a = frame.animate(&fframes::timeline!(
            at 15.12 => 15.19, animate 0.0_f32 => 0.85, Easing::EaseOut,
            at 15.19 => 15.55, animate 0.85_f32 => 0.0, Easing::EaseOut,
        ));

        // ==================== LARGE READABLE CALLOUTS (All Full-Opacity Holds >= 2.1s) ====================
        // Act 2 (4.95s .. 8.25s = 3.30s full hold): Fix broken URIs.
        let cap_fix_a = frame.animate(&fframes::timeline!(
            at 4.70 => 4.95, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 8.25 => 8.55, animate 1.0_f32 => 0.0, Easing::EaseIn,
        ));
        // Act 3A (9.25s .. 11.35s = 2.10s full hold): Light & Dark.
        let cap_theme_a = frame.animate(&fframes::timeline!(
            at 9.05 => 9.25, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 11.35 => 11.55, animate 1.0_f32 => 0.0, Easing::EaseIn,
        ));
        // Act 3B (11.80s .. 13.90s = 2.10s full hold): Mask in one key.
        let cap_mask_a = frame.animate(&fframes::timeline!(
            at 11.60 => 11.80, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 13.90 => 14.10, animate 1.0_f32 => 0.0, Easing::EaseIn,
        ));
        // Act 4 (15.65s .. 18.15s = 2.50s full hold): 0 INET sockets.
        let cap_net_a = frame.animate(&fframes::timeline!(
            at 15.40 => 15.65, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 18.15 => 18.45, animate 1.0_f32 => 0.0, Easing::EaseIn,
        ));
        // Act 5 (19.35s .. 22.25s = 2.90s full hold): Scrub before sharing.
        let cap_scrub_a = frame.animate(&fframes::timeline!(
            at 19.00 => 19.35, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 22.25 => 22.55, animate 1.0_f32 => 0.0, Easing::EaseIn,
        ));

        // Act 6 (22.75s .. 26.0s): Finale
        let finale_alpha = frame.animate(&fframes::timeline!(
            at 22.75 => 23.20, animate 0.0_f32 => 1.0, Easing::EaseOut,
            at 25.40 => 26.00, animate 1.0_f32 => 0.0, Easing::EaseIn,
        ));
        let finale_y = frame.animate(&fframes::timeline!(
            at 22.80, animate 22.0_f32 => 0.0, spring,
        ));

        // Theme tokens (crisp native macOS Dark & Light)
        let win_bg = if is_light { "#f6f7fa" } else { "#161921" };
        let title_bg = if is_light { "#ffffff" } else { "#1e222b" };
        let sidebar_bg = if is_light { "#f1f3f7" } else { "#14171e" };
        let card_bg = if is_light { "#ffffff" } else { "#101318" };
        let card_head = if is_light { "#f6f7f9" } else { "#181c24" };
        let border_col = if is_light { "#d8dde6" } else { "#2c313c" };
        let div_col = if is_light { "#e5e9f0" } else { "#232833" };
        let pill_bg = if is_light { "#eff1f5" } else { "#272c37" };
        let text_pri = if is_light { "#1d1d1f" } else { "#f3f5f8" };
        let text_sec = if is_light { "#5c616c" } else { "#8e95a3" };
        let text_muted = if is_light { "#868b96" } else { "#6f7787" };
        let scheme_col = if is_light { "#0071e3" } else { "#38bdf8" };
        let user_col = if is_light { "#0e7490" } else { "#67e8f9" };
        let pass_col = if is_light { "#c2410c" } else { "#ff9f0a" };
        let port_col = if is_light { "#7e22ce" } else { "#c084fc" };
        let db_col = if is_light { "#15803d" } else { "#4ade80" };
        let param_col = if is_light { "#4338ca" } else { "#818cf8" };
        let green_col = if is_light { "#15803d" } else { "#32d74b" };
        let red_col = if is_light { "#dc2626" } else { "#ff6961" };

        let sidebar_highlight_y = if active_is_scrubber { 236 } else { 156 };
        let toolbar_title = if active_is_scrubber {
            "Secret Scrubber"
        } else {
            "Connection String"
        };

        let input_pw_display = if mask_on {
            "__ODT_SEC_1__"
        } else if is_autofixed {
            "p%40ss%2399"
        } else {
            "p@ss#99"
        };
        let input_pw_color = if mask_on { text_muted } else { pass_col };
        let conn_pw_display = if mask_on { "••••••••" } else { "p@ss#99" };
        let out_pw_display = if mask_on { "__ODT_SEC_1__" } else { "p%40ss%2399" };
        let out_pw_color = if mask_on { text_muted } else { pass_col };
        let out_badge_text = if mask_on { "Safe" } else { "Concealed" };
        let out_badge_color = if mask_on { green_col } else { text_sec };
        let show_red_highlights = !mask_on && !is_autofixed;
        let diag_color = if is_autofixed { green_col } else { red_col };
        let diag_text = if is_autofixed {
            "Valid RFC 3986 connection URI"
        } else {
            "2 issues: Unencoded \"@\" -> %40 · Unencoded \"#\" -> %23"
        };

        fframes::svgr!(
            <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 960" width={WIDTH} height={HEIGHT}>
                <defs>
                    <radialGradient id="glowBlue" cx="0.5" cy="0.5" r="0.5">
                        <stop offset="0" stop-color="#1d4ed8" stop-opacity="0.24" />
                        <stop offset="1" stop-color="#08090d" stop-opacity="0" />
                    </radialGradient>
                    <radialGradient id="glowTeal" cx="0.5" cy="0.5" r="0.5">
                        <stop offset="0" stop-color="#0f766e" stop-opacity="0.18" />
                        <stop offset="1" stop-color="#08090d" stop-opacity="0" />
                    </radialGradient>
                </defs>

                // Deep Linear/Apple dark canvas
                <rect width="1600" height="960" fill="#08090d" />
                <circle cx={420.0 + drift_x} cy="210" r="560" fill="url(#glowBlue)" />
                <circle cx={1240.0 - drift_x * 0.7} cy="770" r="480" fill="url(#glowTeal)" />

                <g opacity={loop_alpha}>
                    // ==================== ACT 1 (0.0s .. 3.5s): BUILT WITH BLOOD ====================
                    <g opacity={intro_alpha} transform={Transform::translate(0, intro_y)}>
                        <rect x="632" y="274" width="336" height="42" rx="21" fill="#141822" stroke="#2c3548" stroke-width="1.3" />
                        <circle cx="662" cy="295" r="5" fill="#32d74b" opacity={pulse} />
                        <text x="682" y="301" font-family={MONO} font-size="16" font-weight="600" fill="#d4dae6">
                            "Open Dev Tools · macOS"
                        </text>

                        <text x="800" y="422" font-family={SANS} font-size="78" font-weight="700" letter-spacing="-2.4" fill="#ffffff" text-anchor="middle">
                            "Built with Blood."
                        </text>
                        <text x="800" y="482" font-family={SANS} font-size="28" font-weight="400" fill="#a1a7b3" text-anchor="middle">
                            "6.3 MB native macOS · Instant launch · Zero Electron"
                        </text>

                        <g opacity={intro_pills_a}>
                            <rect x="292" y="550" width="232" height="50" rx="14" fill="#131722" stroke="#2b3344" stroke-width="1.2" />
                            <text x="408" y="582" font-family={MONO} font-size="18" font-weight="600" fill="#38bdf8" text-anchor="middle">"6.3 MB Native"</text>

                            <rect x="548" y="550" width="232" height="50" rx="14" fill="#131722" stroke="#2b3344" stroke-width="1.2" />
                            <text x="664" y="582" font-family={MONO} font-size="18" font-weight="600" fill="#f3f5f8" text-anchor="middle">"Zero Electron"</text>

                            <rect x="804" y="550" width="244" height="50" rx="14" fill="#131722" stroke="#2b3344" stroke-width="1.2" />
                            <text x="926" y="582" font-family={MONO} font-size="18" font-weight="600" fill="#32d74b" text-anchor="middle">"0 INET Sockets"</text>

                            <rect x="1072" y="550" width="236" height="50" rx="14" fill="#131722" stroke="#2b3344" stroke-width="1.2" />
                            <text x="1190" y="582" font-family={MONO} font-size="18" font-weight="600" fill="#c084fc" text-anchor="middle">"Blood + SwiftUI"</text>
                        </g>
                    </g>

                    // ==================== CAMERA-TRACKED MACOS APP WINDOW (Acts 2..5) ====================
                    <g opacity={win_alpha}>
                        <g transform={Transform::translate(800.0, 480.0)}>
                            <g transform={Transform::scale(cam_zoom)}>
                                <g transform={Transform::translate(-cam_x, -cam_y)}>
                                    // Window drop shadow & frame
                                    <rect x="86" y="64" width="1428" height="832" rx="18" fill="#000000" opacity="0.52" />
                                    <rect x="80" y="54" width="1440" height="840" rx="18" fill={win_bg} stroke={border_col} stroke-width="1.5" />

                                    // Titlebar / toolbar
                                    <rect x="81" y="55" width="1438" height="60" rx="17" fill={title_bg} />
                                    <rect x="81" y="96" width="1438" height="19" fill={title_bg} />
                                    <line x1="80" y1="115" x2="1520" y2="115" stroke={border_col} stroke-width="1" />

                                    // Traffic lights
                                    <circle cx="114" cy="85" r="7" fill="#ff5f57" />
                                    <circle cx="136" cy="85" r="7" fill="#febc2e" />
                                    <circle cx="158" cy="85" r="7" fill="#28c840" />

                                    <text x="196" y="91" font-family={SANS} font-size="18" font-weight="600" fill={text_pri}>
                                        {toolbar_title}
                                    </text>

                                    // Right toolbar pills
                                    <rect x="1156" y="69" width="168" height="32" rx="16" fill={pill_bg} stroke={border_col} stroke-width="1" opacity={s_conn_alpha} />
                                    <text x="1176" y="90" font-family={SANS} font-size="14" font-weight="500" fill={text_pri} opacity={s_conn_alpha}>
                                        "PostgreSQL"
                                    </text>
                                    <text x="1302" y="90" font-family={SANS} font-size="12" fill={text_sec} opacity={s_conn_alpha}>
                                        "↕"
                                    </text>

                                    <rect x="1340" y="69" width="152" height="32" rx="16" fill={pill_bg} stroke={border_col} stroke-width="1" />
                                    <circle cx="1370" cy="85" r="6" fill="none" stroke={if is_light { "#0071e3" } else { text_pri }} stroke-width="1.6" />
                                    <path d="M 1370 79 A 6 6 0 0 1 1370 91 Z" fill={if is_light { "#0071e3" } else { text_pri }} />
                                    <text x="1416" y="90" font-family={SANS} font-size="12.5" font-weight="600" fill={if mask_on { green_col } else { text_sec }} text-anchor="middle">
                                        {if mask_on { "MASK" } else { "EYE" }}
                                    </text>
                                    <circle cx="1464" cy="84" r="5.5" fill="none" stroke={text_sec} stroke-width="1.6" />
                                    <line x1="1468" y1="88" x2="1473" y2="93" stroke={text_sec} stroke-width="1.6" />

                                    // Sidebar
                                    <rect x="81" y="116" width="248" height="777" fill={sidebar_bg} />
                                    <line x1="329" y1="115" x2="329" y2="894" stroke={border_col} stroke-width="1" />

                                    <text x="108" y="144" font-family={SANS} font-size="12" font-weight="600" fill={text_muted}>
                                        "Strings & Config"
                                    </text>

                                    <rect x="96" y={sidebar_highlight_y} width="218" height="36" rx="8" fill="#0a84ff" opacity={if is_light { 0.14 } else { 0.22 }} />

                                    <text x="116" y="179" font-family={SANS} font-size="15" font-weight={if active_is_scrubber { "400" } else { "600" }} fill={if active_is_scrubber { text_sec } else { text_pri }}>
                                        "Connection String"
                                    </text>
                                    <circle cx="298" cy="174" r="4" fill={if is_autofixed { green_col } else { "#ff453a" }} opacity={s_conn_alpha} />

                                    <text x="116" y="219" font-family={SANS} font-size="15" font-weight="400" fill={text_sec}>
                                        ".env & Escaper"
                                    </text>
                                    <text x="116" y="259" font-family={SANS} font-size="15" font-weight={if active_is_scrubber { "600" } else { "400" }} fill={if active_is_scrubber { text_pri } else { text_sec }}>
                                        "Secret Scrubber"
                                    </text>

                                    <text x="108" y="314" font-family={SANS} font-size="12" font-weight="600" fill={text_muted}>
                                        "Inspect & Decode"
                                    </text>
                                    <text x="116" y="346" font-family={SANS} font-size="15" font-weight="400" fill={text_sec}>
                                        "JWT & Auth"
                                    </text>
                                    <text x="116" y="386" font-family={SANS} font-size="15" font-weight="400" fill={text_sec}>
                                        "K8s Secret"
                                    </text>
                                    <text x="116" y="426" font-family={SANS} font-size="15" font-weight="400" fill={text_sec}>
                                        "JSON Diff"
                                    </text>

                                    // Sidebar bottom Zero-Socket proof bar
                                    <line x1="81" y1="846" x2="329" y2="846" stroke={border_col} stroke-width="1" />
                                    <rect x="86" y="851" width="238" height="36" rx="8" fill={green_col} opacity={net_pop_a * 0.16} />
                                    <circle cx="108" cy="870" r="4.5" fill={green_col} opacity={pulse} />
                                    <text x="122" y="875" font-family={MONO} font-size="13" font-weight="600" fill={text_pri}>
                                        "0 INET sockets"
                                    </text>
                                    <text x="312" y="875" font-family={MONO} font-size="12" fill={text_muted} text-anchor="end">
                                        "3 FDs"
                                    </text>

                                    // ==================== CONNECTION STRING WORKSPACE ====================
                                    <g opacity={s_conn_alpha}>
                                        <text x="360" y="148" font-family={SANS} font-size="12" font-weight="700" fill={text_sec}>
                                            "INPUT"
                                        </text>
                                        <text x="408" y="148" font-family={SANS} font-size="12" font-weight="500" fill={text_muted}>
                                            {if is_autofixed { "Fixed" } else { "Raw" }}
                                        </text>

                                        <rect x="360" y="158" width="1128" height="114" rx="10" fill={card_bg} stroke={border_col} stroke-width="1" />

                                        <rect x="601" y="177" width="12" height="22" rx="4" fill="#ff453a" opacity={if show_red_highlights { 0.34 } else { 0.0 }} />
                                        <rect x="630" y="177" width="12" height="22" rx="4" fill="#ff453a" opacity={if show_red_highlights { 0.34 } else { 0.0 }} />

                                        <text x="380" y="194" font-family={MONO} font-size="16">
                                            <tspan fill={scheme_col}>"postgresql://"</tspan>
                                            <tspan fill={user_col}>"app_user"</tspan>
                                            <tspan fill={text_muted}>":"</tspan>
                                            <tspan fill={input_pw_color}>{input_pw_display}</tspan>
                                            <tspan fill={text_muted}>"@"</tspan>
                                            <tspan fill={text_pri}>"db.internal"</tspan>
                                            <tspan fill={port_col}>":5432"</tspan>
                                            <tspan fill={db_col}>"/app_db"</tspan>
                                            <tspan fill={param_col}>"?sslmode"</tspan>
                                            <tspan fill={text_pri}>"=require"</tspan>
                                        </text>

                                        <line x1="360" y1="226" x2="1488" y2="226" stroke={div_col} stroke-width="1" />
                                        <circle cx="382" cy="249" r="4.5" fill={diag_color} />
                                        <text x="398" y="254" font-family={SANS} font-size="14" font-weight="600" fill={diag_color}>
                                            {diag_text}
                                        </text>
                                        <rect x="1390" y="235" width="84" height="28" rx="6" fill={if is_autofixed { green_col } else { "#0a84ff" }} opacity={if is_autofixed { 0.18 } else { 1.0 }} />
                                        <text x="1432" y="254" font-family={SANS} font-size="13" font-weight="600" fill={if is_autofixed { green_col } else { "#ffffff" }} text-anchor="middle">
                                            {if is_autofixed { "Fixed ✓" } else { "Auto-Fix" }}
                                        </text>

                                        // CONNECTION card
                                        <text x="360" y="308" font-family={SANS} font-size="12" font-weight="700" fill={text_sec}>
                                            "CONNECTION"
                                        </text>
                                        <rect x="360" y="318" width="552" height="260" rx="10" fill={card_bg} stroke={border_col} stroke-width="1" />

                                        <text x="380" y="352" font-family={SANS} font-size="14" fill={text_sec}>"Protocol"</text>
                                        <rect x="492" y="332" width="144" height="28" rx="6" fill={pill_bg} stroke={border_col} stroke-width="1" />
                                        <text x="506" y="351" font-family={MONO} font-size="14" fill={text_pri}>"postgresql://"</text>
                                        <line x1="360" y1="370" x2="912" y2="370" stroke={div_col} stroke-width="1" />

                                        <text x="380" y="404" font-family={SANS} font-size="14" fill={text_sec}>"Host : Port"</text>
                                        <text x="492" y="404" font-family={MONO} font-size="15" fill={text_pri}>"db.internal"</text>
                                        <text x="738" y="404" font-family={MONO} font-size="15" fill={text_muted}>":"</text>
                                        <text x="760" y="404" font-family={MONO} font-size="15" fill={text_pri}>"5432"</text>
                                        <line x1="360" y1="422" x2="912" y2="422" stroke={div_col} stroke-width="1" />

                                        <text x="380" y="456" font-family={SANS} font-size="14" fill={text_sec}>"Database"</text>
                                        <text x="492" y="456" font-family={MONO} font-size="15" fill={text_pri}>"app_db"</text>
                                        <line x1="360" y1="474" x2="912" y2="474" stroke={div_col} stroke-width="1" />

                                        <text x="380" y="508" font-family={SANS} font-size="14" fill={text_sec}>"Username"</text>
                                        <text x="492" y="508" font-family={MONO} font-size="15" fill={text_pri}>"app_user"</text>
                                        <line x1="360" y1="526" x2="912" y2="526" stroke={div_col} stroke-width="1" />

                                        <text x="380" y="560" font-family={SANS} font-size="14" fill={text_sec}>"Password"</text>
                                        <text x="492" y="560" font-family={MONO} font-size="15" fill={if mask_on { text_muted } else { text_pri }}>{conn_pw_display}</text>
                                        <rect x="796" y="541" width="44" height="24" rx="5" fill="#0a84ff" opacity={if mask_on { 0.35 } else { 1.0 }} />
                                        <text x="818" y="558" font-family={SANS} font-size="12" font-weight="600" fill="#ffffff" text-anchor="middle">"Raw"</text>
                                        <rect x="844" y="541" width="44" height="24" rx="5" fill={pill_bg} />
                                        <text x="866" y="558" font-family={SANS} font-size="12" font-weight="500" fill={text_sec} text-anchor="middle">"Enc"</text>

                                        // PARAMETERS card
                                        <text x="936" y="308" font-family={SANS} font-size="12" font-weight="700" fill={text_sec}>
                                            "PARAMETERS"
                                        </text>
                                        <text x="1488" y="308" font-family={SANS} font-size="12" fill={text_muted} text-anchor="end">
                                            "1 active"
                                        </text>
                                        <rect x="936" y="318" width="552" height="260" rx="10" fill={card_bg} stroke={border_col} stroke-width="1" />
                                        <rect x="937" y="319" width="550" height="36" rx="9" fill={card_head} />
                                        <text x="996" y="342" font-family={SANS} font-size="12" font-weight="600" fill={text_sec}>"Key"</text>
                                        <text x="1220" y="342" font-family={SANS} font-size="12" font-weight="600" fill={text_sec}>"Value"</text>
                                        <line x1="936" y1="355" x2="1488" y2="355" stroke={div_col} stroke-width="1" />

                                        <rect x="958" y="372" width="18" height="18" rx="4" fill="#0a84ff" />
                                        <text x="967" y="386" font-family={SANS} font-size="13" font-weight="700" fill="#ffffff" text-anchor="middle">"✓"</text>
                                        <text x="996" y="386" font-family={MONO} font-size="15" fill={text_pri}>"sslmode"</text>
                                        <text x="1220" y="386" font-family={MONO} font-size="15" fill={text_pri}>"require"</text>
                                        <line x1="936" y1="406" x2="1488" y2="406" stroke={div_col} stroke-width="1" />

                                        <line x1="936" y1="538" x2="1488" y2="538" stroke={div_col} stroke-width="1" />
                                        <text x="958" y="563" font-family={SANS} font-size="13" font-weight="600" fill={text_pri}>"+ Add"</text>
                                        <text x="1036" y="563" font-family={MONO} font-size="13" fill={scheme_col}>"✓ sslmode"</text>
                                        <text x="1142" y="563" font-family={MONO} font-size="13" fill={text_muted}>"+ connect_timeout"</text>
                                        <text x="1312" y="563" font-family={MONO} font-size="13" fill={text_muted}>"+ application_name"</text>

                                        // OUTPUT card
                                        <rect x="360" y="610" width="1128" height="148" rx="10" fill={card_bg} stroke={if is_autofixed { green_col } else { border_col }} stroke-width={if is_autofixed { "1.6" } else { "1" }} />
                                        <rect x="361" y="611" width="1126" height="44" rx="9" fill={card_head} />
                                        <line x1="360" y1="655" x2="1488" y2="655" stroke={div_col} stroke-width="1" />

                                        <text x="380" y="638" font-family={SANS} font-size="12" font-weight="700" fill={text_sec}>"OUTPUT"</text>
                                        <rect x="444" y="622" width="84" height="22" rx="11" fill={green_col} opacity="0.18" />
                                        <text x="486" y="637" font-family={SANS} font-size="12" font-weight="600" fill={green_col} text-anchor="middle">"Auto-fixed"</text>

                                        <rect x="548" y="619" width="60" height="28" rx="6" fill="#0a84ff" />
                                        <text x="578" y="638" font-family={SANS} font-size="13" font-weight="600" fill="#ffffff" text-anchor="middle">"URI"</text>
                                        <text x="640" y="638" font-family={SANS} font-size="13" fill={text_sec} text-anchor="middle">".env"</text>
                                        <text x="702" y="638" font-family={SANS} font-size="13" fill={text_sec} text-anchor="middle">"psql"</text>
                                        <text x="774" y="638" font-family={SANS} font-size="13" fill={text_sec} text-anchor="middle">"Redacted"</text>
                                        <text x="854" y="638" font-family={SANS} font-size="13" fill={text_sec} text-anchor="middle">"Export ▾"</text>

                                        <text x="1466" y="638" font-family={SANS} font-size="13" font-weight="500" fill={out_badge_color} text-anchor="end">
                                            {out_badge_text}
                                        </text>

                                        <text x="380" y="704" font-family={MONO} font-size="17">
                                            <tspan fill={scheme_col}>"postgresql://"</tspan>
                                            <tspan fill={user_col}>"app_user"</tspan>
                                            <tspan fill={text_muted}>":"</tspan>
                                            <tspan fill={out_pw_color}>{out_pw_display}</tspan>
                                            <tspan fill={text_muted}>"@"</tspan>
                                            <tspan fill={text_pri}>"db.internal"</tspan>
                                            <tspan fill={port_col}>":5432"</tspan>
                                            <tspan fill={db_col}>"/app_db"</tspan>
                                            <tspan fill={param_col}>"?sslmode"</tspan>
                                            <tspan fill={text_pri}>"=require"</tspan>
                                        </text>
                                    </g>

                                    // ==================== SECRET SCRUBBER WORKSPACE (Act 5) ====================
                                    <g opacity={s_scrub_alpha}>
                                        <text x="360" y="152" font-family={SANS} font-size="12" font-weight="700" fill={text_sec}>
                                            "RAW LOG / CURL / STACK TRACE"
                                        </text>
                                        <text x="908" y="152" font-family={SANS} font-size="13" font-weight="600" fill={red_col} text-anchor="end">
                                            "3 secrets"
                                        </text>
                                        <rect x="360" y="164" width="548" height="360" rx="10" fill={card_bg} stroke={border_col} stroke-width="1" />
                                        <text x="380" y="206" font-family={MONO} font-size="14" fill="#c2c8d4">"curl https://api.acme.internal/v1/charge \\"</text>
                                        <text x="380" y="236" font-family={MONO} font-size="14" fill="#98a2b3">"  -H 'Authorization: Bearer "</text>
                                        <text x="380" y="264" font-family={MONO} font-size="14" fill="#ff6961">"  eyJhbGciOiJIUzI1NiJ9.eyJzdWIi...'"</text>
                                        <text x="380" y="314" font-family={MONO} font-size="14" fill="#c2c8d4">"ERROR: postgres://app_user:"</text>
                                        <text x="380" y="342" font-family={MONO} font-size="14" fill="#ff6961">"  p@ss#99%raw@db.internal:5432/app_db"</text>
                                        <text x="380" y="392" font-family={MONO} font-size="14" fill="#c2c8d4">"STRIPE_KEY="</text>
                                        <text x="476" y="392" font-family={MONO} font-size="14" fill="#ff6961">"sk_live_51N9xDemoKey94aF9988"</text>

                                        <text x="936" y="152" font-family={SANS} font-size="12" font-weight="700" fill={text_sec}>
                                            "REDACTED OUTPUT (SAFE FOR SLACK / AI)"
                                        </text>
                                        <rect x="1364" y="135" width="124" height="22" rx="11" fill="#32d74b" opacity="0.16" />
                                        <text x="1426" y="150" font-family={SANS} font-size="12" font-weight="600" fill="#32d74b" text-anchor="middle">
                                            "Safe to Share"
                                        </text>
                                        <rect x="936" y="164" width="552" height="360" rx="10" fill={card_bg} stroke={border_col} stroke-width="1" />
                                        <text x="956" y="206" font-family={MONO} font-size="14" fill="#c2c8d4">"curl https://api.acme.internal/v1/charge \\"</text>
                                        <text x="956" y="236" font-family={MONO} font-size="14" fill="#98a2b3">"  -H 'Authorization: Bearer "</text>
                                        <g opacity={scrub_badges_a}>
                                            <rect x="1194" y="220" width="76" height="22" rx="5" fill="#32d74b" opacity="0.22" />
                                            <text x="1232" y="236" font-family={MONO} font-size="14" font-weight="700" fill="#32d74b" text-anchor="middle">"<JWT_1>"</text>
                                        </g>

                                        <text x="956" y="314" font-family={MONO} font-size="14" fill="#c2c8d4">"ERROR: postgres://app_user:"</text>
                                        <g opacity={scrub_badges_a}>
                                            <rect x="956" y="326" width="114" height="22" rx="5" fill="#32d74b" opacity="0.22" />
                                            <text x="1013" y="342" font-family={MONO} font-size="14" font-weight="700" fill="#32d74b" text-anchor="middle">"<DB_PASS_1>"</text>
                                        </g>
                                        <text x="1076" y="342" font-family={MONO} font-size="14" fill="#c2c8d4">"@db.internal:5432/app_db"</text>

                                        <text x="956" y="392" font-family={MONO} font-size="14" fill="#c2c8d4">"STRIPE_KEY="</text>
                                        <g opacity={scrub_badges_a}>
                                            <rect x="1052" y="376" width="140" height="22" rx="5" fill="#32d74b" opacity="0.22" />
                                            <text x="1122" y="392" font-family={MONO} font-size="14" font-weight="700" fill="#32d74b" text-anchor="middle">"<STRIPE_KEY_1>"</text>
                                        </g>

                                        <text x="360" y="566" font-family={SANS} font-size="12" font-weight="700" fill={text_sec}>
                                            "DETECTED SECRETS"
                                        </text>
                                        <rect x="360" y="578" width="1128" height="218" rx="10" fill={card_bg} stroke={border_col} stroke-width="1" />
                                        <rect x="361" y="579" width="1126" height="38" rx="9" fill={card_head} />
                                        <text x="384" y="603" font-family={SANS} font-size="12" font-weight="600" fill={text_sec}>"Placeholder"</text>
                                        <text x="640" y="603" font-family={SANS} font-size="12" font-weight="600" fill={text_sec}>"Type"</text>
                                        <text x="900" y="603" font-family={SANS} font-size="12" font-weight="600" fill={text_sec}>"Rule"</text>
                                        <text x="1220" y="603" font-family={SANS} font-size="12" font-weight="600" fill={text_sec}>"Status"</text>

                                        <text x="384" y="652" font-family={MONO} font-size="14" font-weight="700" fill="#32d74b">"<JWT_1>"</text>
                                        <text x="640" y="652" font-family={MONO} font-size="14" fill="#e2e6ee">"JWT"</text>
                                        <text x="900" y="652" font-family={SANS} font-size="14" fill="#98a2b3">"Bearer token"</text>
                                        <text x="1220" y="652" font-family={SANS} font-size="14" fill="#32d74b">"Redacted locally"</text>
                                        <line x1="360" y1="674" x2="1488" y2="674" stroke={div_col} stroke-width="1" />

                                        <text x="384" y="712" font-family={MONO} font-size="14" font-weight="700" fill="#32d74b">"<DB_PASS_1>"</text>
                                        <text x="640" y="712" font-family={MONO} font-size="14" fill="#e2e6ee">"DB_PASS"</text>
                                        <text x="900" y="712" font-family={SANS} font-size="14" fill="#98a2b3">"URI credential"</text>
                                        <text x="1220" y="712" font-family={SANS} font-size="14" fill="#32d74b">"Redacted locally"</text>
                                        <line x1="360" y1="734" x2="1488" y2="734" stroke={div_col} stroke-width="1" />

                                        <text x="384" y="772" font-family={MONO} font-size="14" font-weight="700" fill="#32d74b">"<STRIPE_KEY_1>"</text>
                                        <text x="640" y="772" font-family={MONO} font-size="14" fill="#e2e6ee">"STRIPE_KEY"</text>
                                        <text x="900" y="772" font-family={SANS} font-size="14" fill="#98a2b3">"Stripe live key"</text>
                                        <text x="1220" y="772" font-family={SANS} font-size="14" fill="#32d74b">"Redacted locally"</text>
                                    </g>

                                    // ==================== NETWORK TRAFFIC MONITOR POPOVER (Act 4) ====================
                                    <g opacity={net_pop_a} transform={Transform::translate(0, net_pop_y)}>
                                        <rect x="98" y="544" width="424" height="292" rx="14" fill="#151923" stroke="#32d74b" stroke-width="1.6" />
                                        <text x="122" y="582" font-family={SANS} font-size="16" font-weight="700" fill="#ffffff">
                                            "Network Traffic Monitor"
                                        </text>
                                        <circle cx="382" cy="576" r="4.5" fill="#32d74b" opacity={pulse} />
                                        <text x="394" y="581" font-family={SANS} font-size="13" font-weight="600" fill="#32d74b">
                                            "0 Active Sockets"
                                        </text>
                                        <line x1="118" y1="600" x2="502" y2="600" stroke="#2c3342" stroke-width="1" />

                                        <text x="122" y="636" font-family={SANS} font-size="14" fill="#98a2b3">"Open INET/INET6 Sockets"</text>
                                        <text x="498" y="636" font-family={MONO} font-size="14" font-weight="600" fill="#32d74b" text-anchor="end">"0 (libproc)"</text>

                                        <text x="122" y="672" font-family={SANS} font-size="14" fill="#98a2b3">"Peak INET Sockets Seen"</text>
                                        <text x="498" y="672" font-family={MONO} font-size="14" font-weight="600" fill="#f3f5f8" text-anchor="end">"0"</text>

                                        <text x="122" y="708" font-family={SANS} font-size="14" fill="#98a2b3">"Blood Core Capabilities"</text>
                                        <text x="498" y="708" font-family={MONO} font-size="13.5" font-weight="600" fill="#38bdf8" text-anchor="end">"[] (Zero Net / FS)"</text>

                                        <text x="122" y="744" font-family={SANS} font-size="14" fill="#98a2b3">"Open File Descriptors"</text>
                                        <text x="498" y="744" font-family={MONO} font-size="14" fill="#f3f5f8" text-anchor="end">"3 FDs"</text>

                                        <line x1="118" y1="770" x2="502" y2="770" stroke="#2c3342" stroke-width="1" />
                                        <rect x="122" y="786" width="376" height="32" rx="8" fill="#32d74b" opacity="0.15" />
                                        <text x="310" y="807" font-family={SANS} font-size="13" font-weight="600" fill="#32d74b" text-anchor="middle">
                                            "Verified offline — credentials never leave your Mac"
                                        </text>
                                    </g>

                                    // ==================== SIMULATED MACOS CURSOR & CLICK RINGS ====================
                                    <circle cx="1432" cy="249" r={click1_r} fill="none" stroke="#38bdf8" stroke-width="3" opacity={click1_a} />
                                    <circle cx="1370" cy="85" r={click2_r} fill="none" stroke="#38bdf8" stroke-width="3" opacity={click2_a} />
                                    <circle cx="190" cy="870" r={click3_r} fill="none" stroke="#32d74b" stroke-width="3" opacity={click3_a} />

                                    <g opacity={cursor_a} transform={Transform::translate(cursor_x, cursor_y)}>
                                        <path d="M 0 0 L 0 28 L 7.5 21.5 L 13 33 L 17.5 31 L 12 19.5 L 21 19.5 Z" fill="#111318" stroke="#ffffff" stroke-width="2.2" stroke-linejoin="round" />
                                    </g>
                                </g>
                            </g>
                        </g>

                        // ==================== LARGE, EFFORTLESSLY READABLE CALLOUTS ====================
                        // Act 2: Fix broken URIs. (3.30s full hold, sits cleanly below OUTPUT)
                        <g opacity={cap_fix_a}>
                            <rect x="440" y="806" width="720" height="122" rx="22" fill="#0d1017" stroke="#2f394c" stroke-width="1.6" />
                            <text x="800" y="862" font-family={SANS} font-size="44" font-weight="700" letter-spacing="-1.2" fill="#ffffff" text-anchor="middle">
                                "Fix broken URIs."
                            </text>
                            <text x="800" y="902" font-family={SANS} font-size="24" font-weight="400" fill="#a1a7b3" text-anchor="middle">
                                "Raw on top. Encoded below."
                            </text>
                        </g>

                        // Act 3A: Light & Dark. (2.10s full hold)
                        <g opacity={cap_theme_a}>
                            <rect x="470" y="806" width="660" height="122" rx="22" fill="#0d1017" stroke="#38bdf8" stroke-width="1.6" />
                            <text x="800" y="862" font-family={SANS} font-size="44" font-weight="700" letter-spacing="-1.2" fill="#ffffff" text-anchor="middle">
                                "Light & Dark."
                            </text>
                            <text x="800" y="902" font-family={SANS} font-size="24" font-weight="400" fill="#a1a7b3" text-anchor="middle">
                                "Native macOS appearance."
                            </text>
                        </g>

                        // Act 3B: Mask in one key. (2.10s full hold)
                        <g opacity={cap_mask_a}>
                            <rect x="430" y="806" width="740" height="122" rx="22" fill="#0d1017" stroke="#32d74b" stroke-width="1.6" />
                            <text x="800" y="862" font-family={SANS} font-size="44" font-weight="700" letter-spacing="-1.2" fill="#32d74b" text-anchor="middle">
                                "Mask in one key."
                            </text>
                            <text x="800" y="902" font-family={SANS} font-size="24" font-weight="400" fill="#a1a7b3" text-anchor="middle">
                                "⌘⇧M hides passwords on screen."
                            </text>
                        </g>

                        // Act 4: 0 INET sockets. (Right-side editorial block, 2.50s full hold, solid fill zero bleed)
                        <g opacity={cap_net_a}>
                            <rect x="944" y="300" width="588" height="252" rx="24" fill="#0c1018" stroke="#32d74b" stroke-width="1.8" />
                            <circle cx="994" cy="354" r="7" fill="#32d74b" opacity={pulse} />
                            <text x="1016" y="362" font-family={MONO} font-size="20" font-weight="600" fill="#32d74b">
                                "LIVE LIBPROC CHECK"
                            </text>
                            <text x="984" y="438" font-family={SANS} font-size="56" font-weight="700" letter-spacing="-1.8" fill="#ffffff">
                                "0 INET sockets."
                            </text>
                            <text x="984" y="486" font-family={SANS} font-size="26" font-weight="400" fill="#b4bccb">
                                "Secrets never leave your Mac."
                            </text>
                            <text x="984" y="522" font-family={MONO} font-size="20" fill="#38bdf8">
                                "Blood core · caps: []"
                            </text>
                        </g>

                        // Act 5: Scrub before sharing. (2.90s full hold, sits cleanly below DETECTED SECRETS table)
                        <g opacity={cap_scrub_a}>
                            <rect x="420" y="806" width="760" height="122" rx="22" fill="#0d1017" stroke="#32d74b" stroke-width="1.6" />
                            <text x="800" y="862" font-family={SANS} font-size="44" font-weight="700" letter-spacing="-1.2" fill="#ffffff" text-anchor="middle">
                                "Scrub before sharing."
                            </text>
                            <text x="800" y="902" font-family={SANS} font-size="24" font-weight="400" fill="#a1a7b3" text-anchor="middle">
                                "Safe for Slack, tickets & AI."
                            </text>
                        </g>
                    </g>

                    // ==================== ACT 6 (22.75s .. 26.0s): FINALE ====================
                    <g opacity={finale_alpha} transform={Transform::translate(0, finale_y)}>
                        <text x="800" y="218" font-family={SANS} font-size="70" font-weight="700" letter-spacing="-2.0" fill="#ffffff" text-anchor="middle">
                            "Open Dev Tools"
                        </text>
                        <text x="800" y="274" font-family={SANS} font-size="27" font-weight="400" fill="#a1a7b3" text-anchor="middle">
                            "Six native offline utilities. One 6.3 MB app."
                        </text>

                        // 6 bold, cleanly legible tool cards
                        <rect x="170" y="346" width="396" height="148" rx="18" fill="#131722" stroke="#2c3445" stroke-width="1.3" />
                        <text x="206" y="408" font-family={SANS} font-size="26" font-weight="700" fill="#ffffff">"Connection String"</text>
                        <text x="206" y="452" font-family={SANS} font-size="20" fill="#98a2b3">"Parse, fix & export 5 DBs"</text>

                        <rect x="602" y="346" width="396" height="148" rx="18" fill="#131722" stroke="#2c3445" stroke-width="1.3" />
                        <text x="638" y="408" font-family={SANS} font-size="26" font-weight="700" fill="#ffffff">".env & Escaper"</text>
                        <text x="638" y="452" font-family={SANS} font-size="20" fill="#98a2b3">"Escape PEMs & diff .env"</text>

                        <rect x="1034" y="346" width="396" height="148" rx="18" fill="#131722" stroke="#2c3445" stroke-width="1.3" />
                        <text x="1070" y="408" font-family={SANS} font-size="26" font-weight="700" fill="#ffffff">"Secret Scrubber"</text>
                        <text x="1070" y="452" font-family={SANS} font-size="20" fill="#98a2b3">"Redact logs before sharing"</text>

                        <rect x="170" y="530" width="396" height="148" rx="18" fill="#131722" stroke="#2c3445" stroke-width="1.3" />
                        <text x="206" y="592" font-family={SANS} font-size="26" font-weight="700" fill="#ffffff">"JWT & Auth"</text>
                        <text x="206" y="636" font-family={SANS} font-size="20" fill="#98a2b3">"Decode headers & expiry"</text>

                        <rect x="602" y="530" width="396" height="148" rx="18" fill="#131722" stroke="#2c3445" stroke-width="1.3" />
                        <text x="638" y="592" font-family={SANS} font-size="26" font-weight="700" fill="#ffffff">"K8s Secret"</text>
                        <text x="638" y="636" font-family={SANS} font-size="20" fill="#98a2b3">"Decode & encode YAML"</text>

                        <rect x="1034" y="530" width="396" height="148" rx="18" fill="#131722" stroke="#2c3445" stroke-width="1.3" />
                        <text x="1070" y="592" font-family={SANS} font-size="26" font-weight="700" fill="#ffffff">"JSON Diff"</text>
                        <text x="1070" y="636" font-family={SANS} font-size="20" fill="#98a2b3">"Format & structural diff"</text>

                        <rect x="490" y="742" width="620" height="58" rx="14" fill="#121826" stroke="#38bdf8" stroke-width="1.3" />
                        <text x="800" y="779" font-family={MONO} font-size="22" font-weight="600" fill="#67e8f9" text-anchor="middle">
                            "$ brew install --cask open-dev-tools"
                        </text>
                        <text x="800" y="844" font-family={SANS} font-size="20" fill="#8e95a3" text-anchor="middle">
                            "MIT Open Source · macOS 15+ Apple Silicon · Companion odt CLI"
                        </text>
                    </g>
                </g>
            </svg>
        )
    }
}
