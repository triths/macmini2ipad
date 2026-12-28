on findLastTargetIndex(targetItem, itemList)
	set lastIndex to 0
	repeat with i from (count of itemList) to 1 by -1
		if item i of itemList is targetItem then
			set lastIndex to i
			exit repeat
		end if
	end repeat
	if lastIndex is 0 then
		error "未在「添加」菜单中找到目标设备：" & targetItem
	end if
	return lastIndex
end findLastTargetIndex

on run argv
	-- 设备名可通过命令行传入（如 Trikpad），否则使用默认值
	set targetDevice to "Trikpad"
	if (count of argv) > 0 and item 1 of argv is not "" then
		set targetDevice to item 1 of argv
	end if

	beep 1
	beep 1
	tell application "System Settings"
		activate
		delay 1
	end tell
	-- 等待 System Settings 进程就绪（上一次退出后可能还在关闭中）
	tell application "System Events"
		repeat 20 times
			if exists (process "System Settings") then exit repeat
			delay 0.5
		end repeat
	end tell
	tell application "System Events"
		tell process "System Settings"
			click menu item "显示器" of menu "显示" of menu bar item "显示" of menu bar 1
			delay 0.3
			tell group 1 of group 2 of splitter group 1 of group 1 of window "显示器"
				try
					click pop up button "添加"
					delay 0.3
					-- 获取所有菜单项的名称
					set menuItems to name of menu items of menu "添加" of pop up button "添加"
					-- 通过名字查找要准确一些，这里去找最后一个名字的索引，因为如果 ipadpro 有妙控键盘，就会出现两个名字，我们需要最后一个名字，第一个名字是连接键鼠的
					set targetIndex to (my findLastTargetIndex(targetDevice, menuItems))

					-- 点击目标菜单项
					click menu item targetIndex of menu "添加" of pop up button "添加"
				on error errMsg
					display notification errMsg with title "sidecar"
					delay 0.5
				end try
			end tell
		end tell
	end tell
	delay 1
	beep 1
	tell application "System Settings" to quit
end run
