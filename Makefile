PACKAGE_OWNER ?=
PACKAGE_FOLDER ?= somi
ifeq ($(PACKAGE_OWNER),)
  PACKAGE_PREFIX =
else
  PACKAGE_PREFIX = $(PACKAGE_OWNER)-
endif
ROOT_DIR := $(dir $(realpath $(lastword $(MAKEFILE_LIST))))

# data for access and downloading the SOMI main package
SOMI_GIT_REF ?= f01c232e9eff3347eb337a980f8597d126f89f7b
SOMI_FILENAME = SOURCES/$(PACKAGE_PREFIX)somi-$(SOMI_GIT_REF).tar.gz

# data for access and downloading the SOMI manual package
MANUAL_GIT_REF ?= 8e86cd4be98726ca3d46c75e9f04d7e5f0aad3f9
MANUAL_FILENAME = SOURCES/$(PACKAGE_PREFIX)somi-manual-$(MANUAL_GIT_REF).tar.gz

#SOMI_SRC_REPOSITORY = https://gitflic.ru/project/novoscript/somi.git
#SOMI_DOC_REPOSITORY = https://gitflic.ru/project/novoscript/somi-doc.git
#REPO_SOURCE_TYPE = git

SOMI_SRC_REPOSITORY = https://codeload.sourcecraft.tech/evgeny-sabelskiy/somi/tarball/refs/heads/$(SOMI_GIT_REF)
SOMI_DOC_REPOSITORY = https://codeload.sourcecraft.tech/evgeny-sabelskiy/somi-doc/tarball/refs/heads/$(MANUAL_GIT_REF)
REPO_SOURCE_TYPE = http

ifeq ($(REPO_SOURCE_TYPE),http)
$(info Download source from http git archive)
$(SOMI_FILENAME):
	mkdir -p SOURCES
	/usr/bin/curl -sSL -o "$(SOMI_FILENAME)" $(SOMI_SRC_REPOSITORY)
	tar -tzf $(SOMI_FILENAME) || rm -f $(SOMI_FILENAME)
else ifeq ($(REPO_SOURCE_TYPE),git)
$(info Download source from git archive)
$(SOMI_FILENAME):
	mkdir -p SOURCES
	rm -rf SOURCES/$(SOMI_GIT_REF)
	git clone -- $(SOMI_SRC_REPOSITORY) SOURCES/$(SOMI_GIT_REF)/
	cd SOURCES/$(SOMI_GIT_REF) && git checkout $(SOMI_GIT_REF)
	cd SOURCES/$(SOMI_GIT_REF) && rm -rf .git
	tar -czf $(SOMI_FILENAME) -C SOURCES $(SOMI_GIT_REF)
	rm -rf SOURCES/$(SOMI_GIT_REF)
	tar -tzf $(SOMI_FILENAME) > /dev/null || rm -f $(SOMI_FILENAME)
else ifeq ($(REPO_SOURCE_TYPE),local)
$(info Use local repositories)
$(SOMI_FILENAME):
	mkdir -p SOURCES
	rm -rf SOURCES/$(SOMI_GIT_REF)
	cd $(SOMI_SRC_REPOSITORY) && git archive -o $(ROOT_DIR)/$(SOMI_FILENAME) --prefix=somi/ $(SOMI_GIT_REF)
	tar -tzf $(SOMI_FILENAME) > /dev/null || rm -f $(SOMI_FILENAME)
else
exit 1
endif

ifeq ($(REPO_SOURCE_TYPE),http)
$(info Download source from http git archive)
$(MANUAL_FILENAME):
	mkdir -p SOURCES
	/usr/bin/curl -sSL -o "$(MANUAL_FILENAME)" $(SOMI_DOC_REPOSITORY)
	tar -tzf $(MANUAL_FILENAME) || rm -f $(MANUAL_FILENAME)
else ifeq ($(REPO_SOURCE_TYPE),git)
$(info Download source from git archive)
$(MANUAL_FILENAME):
	mkdir -p SOURCES
	rm -rf SOURCES/$(MANUAL_GIT_REF)
	git clone -- $(SOMI_DOC_REPOSITORY) SOURCES/$(MANUAL_GIT_REF)/
	cd SOURCES/$(MANUAL_GIT_REF) && git checkout $(MANUAL_GIT_REF)
	cd SOURCES/$(MANUAL_GIT_REF) && rm -rf .git
	tar -czf $(MANUAL_FILENAME) -C SOURCES $(MANUAL_GIT_REF)
	rm -rf SOURCES/$(MANUAL_GIT_REF)
	tar -tzf $(MANUAL_FILENAME) > /dev/null || rm -f $(MANUAL_FILENAME)
else ifeq ($(REPO_SOURCE_TYPE),local)
$(MANUAL_FILENAME):
	mkdir -p SOURCES
	rm -rf SOURCES/$(MANUAL_GIT_REF)
	cd $(SOMI_DOC_REPOSITORY) && git archive -o $(ROOT_DIR)/$(MANUAL_FILENAME) --prefix=doc-somi/ $(MANUAL_GIT_REF)
	tar -tzf $(MANUAL_FILENAME) > /dev/null || rm -f $(MANUAL_FILENAME)
else
exit 1
endif

sources: $(SOMI_FILENAME) $(MANUAL_FILENAME)

control-stamp: debian/control.in debian/rules.in
	date >control-stamp

prepare: control-stamp
	if [ -e build ] ; then rm -rf build ; fi
	mkdir -p build/deb/somi
	cp -af debian build/deb/somi
	cd build/deb/somi/debian ; for f in $$(ls -1 package-*.in); do mv -f $$f $$(echo $$f | sed -e "s/^package-/$(PACKAGE_PREFIX)/g") ; done
	cd build/deb/somi/debian ; for f in $$(ls -1 *.in | sed -e "s/\.in$$//"); do sed \
	    -e "s/\$${package_owner}/$(PACKAGE_OWNER)/g" \
	    -e "s/\$${package_folder}/$(PACKAGE_FOLDER)/g" \
	    -e "s/\$${package_prefix}/$(PACKAGE_PREFIX)/g" \
	    $$f.in > $$f ; rm -f $$f.in ; done
	ln -s ../../$(FILENAME) build/deb/$(PACKAGE_PREFIX)somi_$$(dpkg-parsechangelog -l build/deb/somi/debian/changelog -S version | sed -e "s/\-[0-9]\+//").orig.tar.gz
	@echo "Build dynamic dependencies..."
	DYNAMIC_BUILD_DEPS=$$(bash build/deb/somi/debian/$(PACKAGE_PREFIX)somi-build.customdeps); \
	    DYNAMIC_CORE_DEPS=$$(bash build/deb/somi/debian/$(PACKAGE_PREFIX)somi-core.customdeps); \
	    if [ -z "$$DYNAMIC_BUILD_DEPS" -o -z "$$DYNAMIC_CORE_DEPS" ]; then \
		echo "Error: Dynamic dependencies scripts failed!"; \
		exit 1; \
	    fi; \
	    echo "Fetched from customdeps: $$DYNAMIC_BUILD_DEPS : $$DYNAMIC_CORE_DEPS"; \
	    sed -i -e "s|@DYNAMIC_BUILD_DEPS@|$$DYNAMIC_BUILD_DEPS|g" -e "s|@DYNAMIC_CORE_DEPS@|$$DYNAMIC_CORE_DEPS|g" build/deb/somi/debian/control
	cd build/deb/somi ; tar -xzf ../../../$(SOMI_FILENAME) --strip-components=1
	cd build/deb/somi/doc/manual ; tar -xzf ../../../../../$(MANUAL_FILENAME) --strip-components=1

deb: sources prepare
	@if [ -n "$$DH_BSIGN_KEYID" ]; then apt-get install --no-install-recommends -y bsign ; fi
	@echo "=== Запуск установки зависимостей ==="
	@cd build/deb/somi && \
	    if sudo mk-build-deps -i -t "apt-get --no-install-recommends -y"; then \
	    echo "=== [УСПЕХ] Зависимости успешно установлены ==="; \
	    echo "Удаляем временный .deb файл..."; \
	    sudo rm -f *build-deps_*_all.deb; \
	else \
	    echo "\n=== [ОШИБКА] Установка завершилась неудачно ==="; \
	    echo "Поиск .deb файла для диагностики..."; \
	    DEB_FILE=$$(ls -t *build-deps_*_all.deb 2>/dev/null | head -n 1); \
	    if [ -z "$$DEB_FILE" ]; then \
		echo "Критическая ошибка: .deb файл не найден в build/deb/somi/"; \
		exit 1; \
	    fi; \
	    echo "Найден файл: $$DEB_FILE"; \
	    echo "\n=== Запуск симуляции установки для выявления конфликтов ==="; \
	    sudo apt-get install ./$$DEB_FILE --no-install-recommends -s || true; \
	    echo "\n=== Список всех требуемых пакетов из метаданных ==="; \
	    dpkg-deb -I ./$$DEB_FILE | grep -E "Depends:|Полагается на:"; \
	    echo "\nВнимание: Файл $$DEB_FILE оставлен для ручного анализа. Удалите его вручную после исправления ошибок."; \
	    exit 1; \
	fi
	cd build/deb/somi ; dpkg-buildpackage --build=binary -uc -us -j$(shell nproc)

clean:
	rm -f control-stamp
	if [ -e build ] ; then rm -rf build ; fi
	if [ -e $(SOMI_FILENAME) ] ; then rm -f $(SOMI_FILENAME) ; fi
	if [ -e $(MANUAL_FILENAME) ] ; then rm -f $(MANUAL_FILENAME) ; fi
