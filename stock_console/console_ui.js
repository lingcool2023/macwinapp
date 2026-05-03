ObjC.import("Foundation");
ObjC.import("AppKit");

var consoleDir = "__CONSOLE_DIR__";

function run(argv) {
  while (true) {
    var apps = loadApps();
    if (apps.length === 0) {
      var emptyChoice = alert(
        "股票软件控制台",
        "还没有注册任何股票软件。",
        ["刷新", "打开控制台目录", "退出"]
      );
      if (emptyChoice === "打开控制台目录") {
        openPath(consoleDir);
      } else if (emptyChoice === "退出") {
        return;
      }
      continue;
    }

    var buttons = apps.map(function (app) {
      var indicator = app.running ? "● " : "○ ";
      return indicator + app.name + " - " + (app.running ? "运行中" : "未运行");
    });
    buttons.push("刷新");
    buttons.push("退出");

    // 找第一个运行中的 app，让它的按钮高亮；没有运行中的则不高亮任何 app
    var firstRunningIndex = -1;
    for (var i = 0; i < apps.length; i++) {
      if (apps[i].running) {
        firstRunningIndex = i;
        break;
      }
    }

    var selected = alert("股票软件控制台", "选择要操作的软件：", buttons, firstRunningIndex);
    if (selected === "退出") {
      return;
    }
    if (selected === "刷新") {
      continue;
    }

    var index = buttons.indexOf(selected);
    if (index >= 0 && index < apps.length) {
      appAction(apps[index]);
    }
  }
}

function appAction(app) {
  var message = app.name + "\n状态: " + (app.running ? "运行中" : "未运行");

  var choice = alert("股票软件控制台", message, ["启动", "停止", "卸载", "返回"]);
  if (choice === "启动") {
    runBackgroundCommand("bin/start_app " + shellQuote(app.id));
    $.NSThread.sleepForTimeInterval(3);  // 等 3 秒让进程启动
  } else if (choice === "停止") {
    runTask(consoleDir + "/bin/stop_app", [ app.id ]);
  } else if (choice === "卸载") {
    var confirm = alert("确认卸载", "确定要卸载 " + app.name + " 吗？\n这将停止软件并删除所有数据。", ["取消", "确定"]);
    if (confirm === "确定") {
      runTask(consoleDir + "/bin/uninstall_app", [ app.id, "--force" ]);
      return;  // 卸载后回到主界面
    }
  }
}

function loadApps() {
  var result = runTask(consoleDir + "/bin/list_apps_json", []);
  if (result.status !== 0) {
    alert("读取失败", result.stderr || result.stdout || "无法读取应用列表", ["好"]);
    return [];
  }
  var data = JSON.parse(result.stdout || '{"apps":[]}');
  return data.apps || [];
}

function showShellCommandResult(title, scriptPath) {
  var shellCommand = "cd " + shellQuote(consoleDir) + " && " + shellQuote(scriptPath);
  var result = runTask("/bin/bash", ["-l", "-c", shellCommand]);
  var text = (result.stdout || "") + (result.stderr || "");
  if (result.status === 0) {
    if (title.indexOf("启动 ") === 0) {
      return;
    }
    text = "操作已完成。";
  } else if (text.trim() === "") {
    text = "操作失败。";
  }
  alert(title, text, ["好"]);
}

function runBackgroundCommand(commandText) {
  var logPath = ObjC.unwrap($.NSHomeDirectory()) + "/stock_console_ui.log";
  var fullCommand =
    "cd " + shellQuote(consoleDir) +
    " && " + commandText +
    " >> " + shellQuote(logPath) + " 2>&1";
  var scriptPath = ObjC.unwrap($.NSTemporaryDirectory()) + "stock_console_launch_" + String(Date.now()) + ".command";
  var scriptText =
    "#!/bin/bash -l\n" +
    "osascript -e 'tell application \"Terminal\" to set miniaturized of front window to true' >/dev/null 2>&1 &\n" +
    fullCommand + "\n" +
    "/bin/rm -f " + shellQuote(scriptPath) + "\n" +
    "osascript -e 'delay 0.3' -e 'tell application \"Terminal\" to close front window' >/dev/null 2>&1 &\n" +
    "exit 0\n";

  var ok = $(scriptText).writeToFileAtomicallyEncodingError(
    $(scriptPath),
    true,
    $.NSUTF8StringEncoding,
    null
  );
  if (!ok) {
    alert("启动失败", "无法创建启动脚本。", ["好"]);
    return;
  }

  var chmodTask = $.NSTask.alloc.init;
  chmodTask.setLaunchPath($("/bin/chmod"));
  chmodTask.setArguments($([ "755", scriptPath ]));
  chmodTask.launch;
  chmodTask.waitUntilExit;

  var task = $.NSTask.alloc.init;
  task.setLaunchPath($("/usr/bin/open"));
  task.setArguments($([ "-g", "-j", "-a", "/System/Applications/Utilities/Terminal.app", scriptPath ]));

  try {
    task.launch;
  } catch (error) {
    alert("启动失败", String(error), ["好"]);
  }
}

function runTask(path, args) {
  var task = $.NSTask.alloc.init;
  task.setLaunchPath($(path));
  task.setArguments($(args));
  task.setCurrentDirectoryPath($(consoleDir));
  task.setEnvironment(baseEnvironment());

  var stdoutPipe = $.NSPipe.pipe;
  var stderrPipe = $.NSPipe.pipe;
  task.setStandardOutput(stdoutPipe);
  task.setStandardError(stderrPipe);

  try {
    task.launch;
    task.waitUntilExit;
  } catch (error) {
    return { status: 1, stdout: "", stderr: String(error) };
  }

  return {
    status: task.terminationStatus,
    stdout: readPipe(stdoutPipe),
    stderr: readPipe(stderrPipe)
  };
}

function baseEnvironment() {
  var env = $.NSProcessInfo.processInfo.environment.mutableCopy;
  env.setObjectForKey($(ObjC.unwrap(env.objectForKey("HOME")) || $.NSHomeDirectory()), "HOME");
  env.setObjectForKey($("/usr/bin:/bin:/usr/sbin:/sbin"), "PATH");
  env.setObjectForKey($("en_US.UTF-8"), "LANG");
  env.setObjectForKey($("en_US.UTF-8"), "LC_ALL");
  env.setObjectForKey($(ObjC.unwrap($.NSTemporaryDirectory()) || "/tmp"), "TMPDIR");
  return env;
}

function readPipe(pipe) {
  var data = pipe.fileHandleForReading.readDataToEndOfFile;
  var string = $.NSString.alloc.initWithDataEncoding(data, $.NSUTF8StringEncoding);
  return ObjC.unwrap(string) || "";
}

function alert(title, message, buttons, defaultIndex) {
  var panel = $.NSAlert.alloc.init;
  panel.setMessageText($(title));
  panel.setInformativeText($(message));
  buttons.forEach(function (button) {
    panel.addButtonWithTitle($(button));
  });

  // 控制哪个按钮高亮（蓝色）
  if (defaultIndex !== undefined) {
    // 先取消第一个按钮的默认高亮
    panel.buttons.objectAtIndex(0).setKeyEquivalent($(""));
    // 如果指定了有效索引，让那个按钮高亮
    if (defaultIndex >= 0 && defaultIndex < buttons.length) {
      panel.buttons.objectAtIndex(defaultIndex).setKeyEquivalent($("\r"));
    }
  }

  var response = panel.runModal;
  var index = response - $.NSAlertFirstButtonReturn;
  return buttons[index] || buttons[0];
}

function openPath(path) {
  $.NSWorkspace.sharedWorkspace.openFile($(path));
}

function shellQuote(text) {
  return "'" + String(text).replace(/'/g, "'\"'\"'") + "'";
}
