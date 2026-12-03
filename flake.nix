{
	inputs = {
		nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
		lak.url = "github:LAK132/lak";
	};

	outputs = { self, nixpkgs, lak }:
	let
		lib = nixpkgs.lib;
		forAllSystems = lib.genAttrs lib.platforms.linux;
	in
	{
		packages = forAllSystems (system:
		let
			pkgs = nixpkgs.legacyPackages.${system};
			lak-pkgs = lak.packages.${system};
			wrap2nix = "${lak-pkgs.wrap2nix}/bin/wrap2nix";
			gitRev = self.shortRev or self.dirtyShortRev or "unknown";
		in
		{
			binex = pkgs.callPackage ./package.nix {
				wrap2nix = wrap2nix;
				git_hash = gitRev;
			};
			default = self.packages.${system}.binex;
		});
	};
}
