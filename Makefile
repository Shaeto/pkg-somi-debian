PACKAGE_OWNER ?=
PACKAGE_FOLDER ?= somi
ifeq ($(PACKAGE_OWNER),)
  PACKAGE_PREFIX =
else
  PACKAGE_PREFIX = $(PACKAGE_OWNER)-
endif
ROOT_DIR := $(dir $(realpath $(lastword $(MAKEFILE_LIST))))

# data for access and downloading the SOMI main package
SOMI_GIT_REF ?= ea28358312782fa457747b5c90c3c251bbdd290a
SOMI_FILENAME = SOURCES/$(PACKAGE_PREFIX)somi-$(SOMI_GIT_REF).tar.gz

# data for access and downloading the SOMI manual package
MANUAL_GIT_REF ?= 8e86cd4be98726ca3d46c75e9f04d7e5f0aad3f9
MANUAL_FILENAME = SOURCES/$(PACKAGE_PREFIX)somi-manual-$(MANUAL_GIT_REF).tar.gz

#SOMI_SRC_REPOSITORY = https://gitflic.ru/project/novoscript/somi.git
#SOMI_DOC_REPOSITORY = https://gitflic.ru/project/novoscript/somi-doc.git
#REPO_SOURCE_TYPE = git

ifeq ($(GITHUB_ACTIONS),true)
    DEFAULT_SOMI_SRC_REPOSITORY = https://github.com/Shaeto/somi/archive/$(SOMI_GIT_REF).tar.gz
    DEFAULT_SOMI_DOC_REPOSITORY = https://github.com/Shaeto/somi-doc/archive/$(MANUAL_GIT_REF).tar.gz
    DEFAULT_REPO_SOURCE_TYPE = http
else
    DEFAULT_SOMI_SRC_REPOSITORY = https://codeload.sourcecraft.tech/novoscript/somi/tarball/refs/heads/$(SOMI_GIT_REF)
    DEFAULT_SOMI_DOC_REPOSITORY = https://codeload.sourcecraft.tech/novoscript/somi-doc/tarball/refs/heads/$(MANUAL_GIT_REF)
    DEFAULT_REPO_SOURCE_TYPE = http
endif

SOMI_SRC_REPOSITORY ?= $(DEFAULT_SOMI_SRC_REPOSITORY)
SOMI_DOC_REPOSITORY ?= $(DEFAULT_SOMI_DOC_REPOSITORY)
REPO_SOURCE_TYPE ?= $(DEFAULT_REPO_SOURCE_TYPE)

ifeq ($(REPO_SOURCE_TYPE),http)
$(info Download source from http git archive)
$(SOMI_FILENAME):
	mkdir -p SOURCES
	/usr/bin/curl -sSL -o "$(SOMI_FILENAME)" $(SOMI_SRC_REPOSITORY)
	tar -tzf $(SOMI_FILENAME) > /dev/null || rm -f $(SOMI_FILENAME)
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
	tar -tzf $(MANUAL_FILENAME) > /dev/null || rm -f $(MANUAL_FILENAME)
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

DIST_SUFFIX ?=
DIST_NAME ?= unstable

BUILD_DIR = build/deb/somi

BUILD_NPROC ?= 16
REAL_NPROC := $(shell nproc)
# Выбираем минимальное значение между BUILD_NPROC и REAL_NPROC
JOBS := $(shell printf "%s\n%s\n" $(BUILD_NPROC) $(REAL_NPROC) | sort -n | head -n1)

ifeq ($(strip $(DEB_BUILD_PROFILES)),)
    export DEB_BUILD_PROFILES = pkg.somi.bookworm
endif

sources: $(SOMI_FILENAME) $(MANUAL_FILENAME)

control-stamp: debian/control.in debian/rules.in
	date >control-stamp

prepare: control-stamp
	if [ -e build ] ; then rm -rf build ; fi
	mkdir -p $(BUILD_DIR)
	cp -af debian $(BUILD_DIR)
	cd $(BUILD_DIR)/debian ; for f in $$(ls -1 package-*.in); do mv -f $$f $$(echo $$f | sed -e "s/^package-/$(PACKAGE_PREFIX)/g") ; done
	cd $(BUILD_DIR)/debian ; for f in $$(ls -1 *.in | sed -e "s/\.in$$//"); do sed \
	    -e "s/\$${package_owner}/$(PACKAGE_OWNER)/g" \
	    -e "s/\$${package_folder}/$(PACKAGE_FOLDER)/g" \
	    -e "s/\$${package_prefix}/$(PACKAGE_PREFIX)/g" \
	    $$f.in > $$f ; rm -f $$f.in ; done
	ln -s ../../$(FILENAME) build/deb/$(PACKAGE_PREFIX)somi_$$(dpkg-parsechangelog -l $(BUILD_DIR)/debian/changelog -S version | sed -e "s/\-[0-9]\+//").orig.tar.gz
	cd $(BUILD_DIR) ; tar --no-same-owner -xzf ../../../$(SOMI_FILENAME) --strip-components=1
	cd $(BUILD_DIR)/doc/manual ; tar --no-same-owner -xzf ../../../../../$(MANUAL_FILENAME) --strip-components=1
	# Модификация версии в копии debian/changelog
	if [ -n "$(DIST_SUFFIX)" ]; then \
	    cd $(BUILD_DIR) && \
	        BASE_VER=$$(dpkg-parsechangelog -S Version) && \
	        sed -i "1s/($${BASE_VER}) [^;]*/($${BASE_VER}~$(DIST_SUFFIX)) $(DIST_NAME)/" debian/changelog; \
	fi

deb: sources prepare
	@if [ -n "$$DH_BSIGN_KEYID" ]; then apt-get install --no-install-recommends -y bsign ; fi
	@echo "=== Запуск установки зависимостей ==="
	@cd $(BUILD_DIR) && \
	    if sudo --preserve-env=DEB_BUILD_PROFILES mk-build-deps -i -t "apt-get --no-install-recommends -y"; then \
	    echo "=== [УСПЕХ] Зависимости успешно установлены ==="; \
	    echo "Удаляем временный .deb файл..."; \
	    sudo rm -f *build-deps_*_all.deb; \
	else \
	    echo "\n=== [ОШИБКА] Установка завершилась неудачно ==="; \
	    echo "Поиск .deb файла для диагностики..."; \
	    DEB_FILE=$$(ls -t *build-deps_*_all.deb 2>/dev/null | head -n 1); \
	    if [ -z "$$DEB_FILE" ]; then \
		echo "Критическая ошибка: .deb файл не найден в $(BUILD_DIR)/"; \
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
	@echo "Используем потоков: $(JOBS) (лимит: $(BUILD_NPROC), доступно: $(REAL_NPROC))"
	cd $(BUILD_DIR) ; dpkg-buildpackage --build=binary -uc -us -j$(JOBS)

clean:
	rm -f control-stamp
	if [ -e build ] ; then rm -rf build ; fi
	if [ -e $(SOMI_FILENAME) ] ; then rm -f $(SOMI_FILENAME) ; fi
	if [ -e $(MANUAL_FILENAME) ] ; then rm -f $(MANUAL_FILENAME) ; fi
