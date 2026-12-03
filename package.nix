{
	pkgs,
	stdenv,
	lib,
	applyPatches,
	fetchgit,
	fetchzip,
	fetchurl,
	fetchpatch,
	fetchFromGitHub,
	git,
	meson,
	ninja,
	gcc,
	cmake,
	pkg-config,
	python3,
	sdl3,
	libglvnd,
	libgbm,
	libxau,
	libxdmcp,
	libxcb,
	libx11,
	libxrandr,
	libffi,
	libxkbcommon,
	libdecor,
	wayland-scanner,
	wayland-protocols,
	egl-wayland,
	wayland,
	cairo,
	makeWrapper,

	wrap2nix,

	lak_bounds_checks ? "debug",
	lak_backend ? "sdl3",
	lak_renderer ? [
		"softrender"
		"opengl"
	],

	git_hash ? "unknown",
}:

let
	readWrap = w: import (pkgs.runCommand "wrap2nix" {} ''${wrap2nix} ${w} $out'');

	wrapDiff = parent: name: wrap: src: if wrap?diff_files then (applyPatches {
		name = "patched-${name}";
		src = src;
		patches = lib.forEach (lib.flatten [wrap.diff_files]) (diff: "${parent}/subprojects/packagefiles/${diff}");
	}) else src;

	wrapPatch = parent: name: wrap: if wrap?patch_directory then ''
		cp -r \
			"${parent}/subprojects/packagefiles/${wrap.patch_directory}/." \
			"$out/"
	'' else "";

	wrapGit = parent: name: wrap-git:
		wrapDiff parent name wrap-git (fetchgit {
			url = wrap-git.url;
			rev = wrap-git.revision;
			hash = wrap-git.nix-hash;
			deepClone = if wrap-git?depth then wrap-git.depth != "1" else false;
			postFetch = wrapPatch parent name wrap-git;
		});

	wrapFile = parent: name: wrap-file:
		wrapDiff name wrap-file (fetchzip {
			name = name;
			url = wrap-file.source_url;
			hash = wrap-file.nix-hash;
			postFetch = wrapPatch parent name wrap-file;
			stripRoot = true; # :TODO:
		});

	wrap = parent: name:
		let
			wrap-nix1 = readWrap "${parent}/subprojects/${name}.wrap";
			wrap-nix = if wrap-nix1?wrap-redirect
				then readWrap "${parent}/subprojects/${wrap-nix1.wrap-redirect.filename}"
				else wrap-nix1;
			src =
				if wrap-nix?wrap-git then (wrapGit parent name wrap-nix.wrap-git) else
				if wrap-nix?wrap-file then (wrapFile parent name wrap-nix.wrap-file) else
				null;
		in
		{
			name = name;
			src = src;
		};

	symlinkWrap = d: w: ''
		ln -s "${w.src}" "${d}/${w.name}"
	'';

	symlinkSubproject = w: symlinkWrap "subprojects" w;

	lak = wrap ./. "lak";

	wraps = [
		lak
	] ++ (lib.forEach ([
		"glm-1.0.2"
		"ImFileDialog"
		"imgui_club"
		"imgui-node-editor"
		"imgui"
		"ImGuiColorTextEdit"
		"implot"
		"implot3d"
		"stb-f1c79c0"
	]) (w: wrap lak.src w));

	symlinkSubprojects = lib.concatMapStrings symlinkSubproject wraps;

	nativeBuildInputs = [
		git
		meson
		ninja
		gcc
		cmake
		pkg-config
		python3
		sdl3
	] ++ lib.optionals stdenv.hostPlatform.isLinux [
		libglvnd
		libgbm
		libxau
		libxdmcp
		libxcb
		libx11
		libxrandr
		libffi
		libxkbcommon
		libdecor
		wayland-scanner
		wayland-protocols
		egl-wayland
		wayland
		cairo
	];
in
stdenv.mkDerivation (finalAttrs: {
	pname = "binex";
	version = "v1.0.1";
	meta.maintainers = [{
		name = "LAK132";
		github = "LAK132";
		githubId = 1386467;
	}];

	src = ./.;

	nativeBuildInputs = nativeBuildInputs ++ [
		makeWrapper
	];

	buildInputs = [
		sdl3
	] ++ lib.optionals stdenv.hostPlatform.isLinux [
		libxkbcommon
		wayland
	];

	mesonFlags = [
		(lib.mesonOption "lak_bounds_checks" lak_bounds_checks)
		(lib.mesonOption "lak_backend" lak_backend)
		(lib.mesonOption "lak_renderer" (lib.strings.join "," lak_renderer))
		(lib.mesonBool "sdl2_from_source" false)
	];

	postPatch = ''
		${symlinkSubprojects}

		echo "echo \"#ifndef GIT_HASH\" > \$1" > generate_git_file.sh
		echo "echo \"#define GIT_HASH \\\"${git_hash}\\\"\" >> \$1" >> generate_git_file.sh
		echo "echo \"#endif\" >> \$1" >> generate_git_file.sh
		echo "echo \"#ifndef GIT_TAG\" >> \$1" >> generate_git_file.sh
		echo "echo \"#define GIT_TAG \\\"${finalAttrs.version}\\\"\" >> \$1" >> generate_git_file.sh
		echo "echo \"#endif\" >> \$1" >> generate_git_file.sh
	'';
})
