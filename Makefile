APP := build/Menubar Todo.app
INSTALLED := /Applications/Menubar Todo.app

.PHONY: app run install uninstall test icon clean

## Build the .app bundle into ./build
app:
	./scripts/build-app.sh

## Build, then (re)launch from ./build
run: app
	@pkill -x MenubarTodo 2>/dev/null || true
	open "$(APP)"

## Build, copy to /Applications, and launch it from there
install: app
	@pkill -x MenubarTodo 2>/dev/null || true
	rm -rf "$(INSTALLED)"
	cp -R "$(APP)" "$(INSTALLED)"
	open "$(INSTALLED)"

uninstall:
	@pkill -x MenubarTodo 2>/dev/null || true
	rm -rf "$(INSTALLED)"

test:
	swift test

## Re-render the app icon from assets/icon.svg
icon:
	./scripts/make-icon.sh

clean:
	rm -rf .build build
