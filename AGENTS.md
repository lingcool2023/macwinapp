<claude-mem-context>
# Memory Context

# [macwinapp] recent context, 2026-05-03 11:28pm GMT+8

Legend: 🎯session 🔴bugfix 🟣feature 🔄refactor ✅change 🔵discovery ⚖️decision 🚨security_alert 🔐security_note
Format: ID TIME TYPE TITLE
Fetch details: get_observations([IDs]) | Search: mem-search skill

Stats: 50 obs (14,390t read) | 368,545t work | 96% savings

### May 2, 2026
142 11:19p 🔵 同花顺远航版 installed to 同花顺远航版/bin/ but has no hevo.exe or hexin.exe
145 " 🔵 远航版主程序确定为 happ.exe（32-bit PE32 .NET），脚本检测逻辑需要更新
146 " ✅ Post-install .NET Core ICU workaround applied manually to THS_Yuanhang bottle
147 11:20p 🟣 同花顺远航版 registered to stock_console with correct happ.exe path
148 " 🟣 stock_console confirms both 同花顺标准版 and 远航版 registered side-by-side
149 " 🔵 stock_apps.json confirms 远航版 inherited same CEF GPU args and .NET env as standard 同花顺
150 " 🟣 同花顺远航版 11.8.1.8 成功在 Mac (Apple M3 Pro) 上通过 Voltel/CrossOver Wine 26.1 安装并运行
151 11:39p 🔵 同花顺远航版 (thsyh) login UI renders blank white screen
152 " 🔵 Project macwinapp contains multiple ths-related files and installers
153 " 🔵 Root cause of blank white login screen identified in thsyh runtime logs
154 " 🔵 thsyh runs under old Whisky bottle path not new Voltel path
155 11:40p 🔵 thsyh hexinlauncher repeatedly restarts without launching happ.exe main process
156 " 🔵 Hevo app initializes successfully then crashes in cyclic restart loop
157 11:41p 🔵 thsyh happ.exe requires .NET 5.0 runtime under CrossOver Wine
158 " 🔵 mscoree.dll exists in both bottle system dirs and CrossOver Wine engine but WINEDLLOVERRIDES disables it
159 11:42p 🟣 Added 同花顺远航版 (ths_yuanhang) app preset to stock_console
160 11:49p ✅ Refined ths_yuanhang runtime args in stock_apps.json
161 " 🔵 stock_apps.json still contains launcher=1 and disable-software-rasterizer
162 " ✅ Synchronized stock_apps.json args between ths and ths_yuanhang presets
163 " 🔵 register_app PRESETS still has launcher=1 and disable-software-rasterizer despite prior patches
164 " ✅ register_app PRESETS finally synchronized with stock_apps.json
165 11:50p ✅ Updated thsyh/install.sh help text to reference ths_yuanhang scripts
166 11:51p ✅ 同花顺远航版 successfully restarted with updated args
167 " 🔵 同花顺远航版 app is running but Vulkan renderer bypasses SwiftShader config
168 " 🔵 Wine uses Vulkan for D3D10/11 apps, bypassing --use-gl=swiftshader
169 " 🔵 Found Wine Direct3D registry key path for renderer configuration
170 11:52p ✅ Set Wine Direct3D registry to force OpenGL renderer for ths_yuanhang bottle
172 11:53p 🔵 CEF args confirmed on happ.exe process; start.exe launcher lacks --disable-vulkan
173 " ✅ Removed --use-gl=swiftshader and --in-process-gpu from ths_yuanhang args
174 11:54p 🔵 Reduced CEF args confirmed on happ.exe; no separate CefSharp subprocess spawned
175 " 🔵 App references CefSharp.Core and BrowserSubprocess in happ.dll
176 " 🔵 Product.Voyager.dll revealed as app's login module with CefSharp-based UI
177 11:55p 🔵 Hevo.Sdk.dll contains extensive CEF configuration API including BrowserSubprocessPath and debug logging
178 " 🔵 News/information section text color persists as white (unresolved)
### May 3, 2026
179 12:19a 🔴 White text visibility issue reported
180 12:26a 🔵 远航版 (Yuanhang version) debugging work requested
181 3:58p ⚖️ 远航版调试记录存储决策
187 " 🔴 同花顺远航版资讯白屏问题已修复
182 3:59p 🔵 Debugging session initiated for THS 远航版 information page white screen
183 " 🔵 debug_notes.md file not found in current project directory
184 " 🔵 DEBUG_NOTES.md found in thsyh directory (case-sensitive mismatch)
185 " 🔵 THS 远航版资讯白屏根因定位到 CefSharp WinForms 子窗口合成问题
186 " 🔵 Run log reveals cxcompatdb error in window-over engine
S125 THS 远航版 white screen fix — OSR assembly patching of CefSharp.WinForms.dll to replace SetAsChild with SetAsWindowless, test launched awaiting user verification on 资讯 page (May 3 at 4:54 PM)
S126 THS 远航版 white screen fix — OSR patching discovered severe CEF subprocess crashes (0xC0000005), user reverted patched DLL back to original (May 3 at 4:54 PM)
S127 Debug white screen on THS远航版 browser (资讯 page) under CrossOver window-over engine; investigate OSR patching and compatdb bypass approaches (May 3 at 5:04 PM)
S128 Debug white screen on THS远航版 browser (资讯 page) under CrossOver window-over engine; investigating both OSR patching and compatdb bypass approaches (May 3 at 5:06 PM)
S129 Debug white screen on THS远航版 browser (资讯 page) under CrossOver window-over engine — systematic triage of all approaches completed, proposing cxcompatdb.so binary patching as last resort (May 3 at 5:07 PM)
S131 Diagnose white screen on THS远航版 CEF browser page — created enhanced Windows diagnostic script, awaiting user input on error details or Windows diagnostic output (May 3 at 5:09 PM)
S132 Diagnose white screen on THS远航版 — user attempted to share screenshot of error but Claude cannot see embedded images; asked user to save screenshot to file path or describe error text (May 3 at 5:10 PM)
S130 Create enhanced Windows diagnostic script and pivot to cross-platform comparison approach for THS远航版 white screen debug (May 3 at 5:10 PM)
S133 Diagnose white screen on THS远航版 CEF browser — created enhanced Windows diagnostic script, awaiting user to run it or share error details (May 3 at 5:11 PM)
S134 Diagnose white screen on THS远航版 CEF browser — session stalled on repeated requests for error details from user (May 3 at 5:16 PM)
188 9:16p 🔴 Fixed cross-app process killing in uninstall_app
189 9:25p ✅ Confirmed uninstall_app patch applied and verified
190 9:27p 🔴 Added bottle path safety check to prevent accidental data deletion
191 " ⚖️ Confirmed scopes are distinct between ths and ths_yuanhang
193 9:42p 🟣 New ths_qht directory created for 同花顺期货通 installation
194 " ✅ THS QHT install verification complete, now reviewing scripts and docs
195 9:50p 🟣 User requested GitHub repository setup for macwinapp project

Access 369k tokens of past work via get_observations([IDs]) or mem-search skill.
</claude-mem-context>