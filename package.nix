{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  perl,
  git,
  python3,
  util-linux,
  coreutils,
  dbus,
  # Source overrides. The default is the fork's `encrypt-defaults` branch:
  # upstream develop (rc.3) plus the SDK patch that makes sending work again
  # (spartanz51/tutabridge#145). Go back to spartanz51 once it is merged.
  owner ? "ninjapanzer",
  version ? "0.2.0-rc.3-encrypt-defaults",
  rev ? "f455943cba8b131a380dd37ef9c86cc9ea232330",
  hash ? "sha256-YjTGl7DuQgELxKstBARvBoUDITqs1AH/hS4FodEljyo=",
  # Same Cargo.lock as upstream unless the fork touches dependencies.
  cargoHash ? "sha256-5q0PmUVD5UWKdbjv0fB2UfUaziTNnPfEZ23RB1dwVKU=",
}:

rustPlatform.buildRustPackage {
  pname = "tutabridge";
  inherit version cargoHash;

  src = fetchFromGitHub {
    inherit owner rev hash;
    repo = "tutabridge";
    # tuta-repo is the official Tuta release the SDK is generated from
    # (sdk/BASE); sdk/patches go on top of it.
    fetchSubmodules = true;
  };

  nativeBuildInputs = [
    pkg-config
    # bundled-sqlcipher-vendored-openssl builds OpenSSL from source
    perl
    # git apply for sdk/patches, python3 for the sdk/EXPECTED digest
    git
    python3
  ];

  # Since 0.2.0 the tuta-sdk path dependencies live in sdk/generated, which
  # upstream's scripts/sdk-prepare.py writes: the official Tuta release in
  # tuta-repo, with sdk/patches applied, then the paths in its EXPORT list
  # copied out. That script drives git on the submodule, and a fetched
  # source has no .git, so the same steps run here on plain files. The
  # result must match the content digest upstream recorded in sdk/EXPECTED,
  # so a patch that applies differently outside git fails the build instead
  # of building a different SDK.
  postPatch = ''
    # The fake `pass` in these tests calls /bin/cat and /bin/rm, which the
    # build sandbox does not have (it has /bin/sh only).
    substituteInPlace tests/pass_session.rs \
      --replace-fail /bin/cat ${coreutils}/bin/cat \
      --replace-fail /bin/rm ${coreutils}/bin/rm

    sdk_base=$(sed -n 's/^commit=//p' sdk/BASE)
    expected_base=$(sed -n 's/^base=//p' sdk/EXPECTED)
    expected_content=$(sed -n 's/^content=//p' sdk/EXPECTED)
    if [ "$sdk_base" != "$expected_base" ]; then
      echo "sdk/BASE ($sdk_base) and sdk/EXPECTED ($expected_base) name different Tuta commits" >&2
      exit 1
    fi

    for p in $(LC_ALL=C ls sdk/patches/*.patch); do
      git apply --directory=tuta-repo --whitespace=nowarn "$p"
    done

    rm -rf sdk/generated
    mkdir -p sdk/generated
    for path in Cargo.toml LICENSE.txt tuta-sdk/rust \
      test/tests/api/worker/crypto/CompatibilityTestData.json; do
      mkdir -p "sdk/generated/$(dirname "$path")"
      cp -r "tuta-repo/$path" "sdk/generated/$path"
    done

    actual_content=$(python3 - sdk/generated <<'EOF'
    import hashlib, sys
    from pathlib import Path
    root = Path(sys.argv[1])
    h = hashlib.sha256()
    files = sorted((p for p in root.rglob('*') if p.is_file()),
                   key=lambda p: p.relative_to(root).as_posix().encode())
    for p in files:
        name = p.relative_to(root).as_posix().encode()
        data = p.read_bytes()
        h.update(len(name).to_bytes(8, 'big')); h.update(name)
        h.update(len(data).to_bytes(8, 'big')); h.update(data)
    print(h.hexdigest())
    EOF
    )
    if [ "$actual_content" != "$expected_content" ]; then
      echo "sdk/generated digest $actual_content is not sdk/EXPECTED's $expected_content" >&2
      exit 1
    fi
  '';

  buildInputs = [
    # libdbus-sys, via the keyring crate's Secret Service backend
    dbus
  ];

  # service::lifecycle_tests' reap fixture starts its daemon with
  # `setsid`, which the build sandbox does not have without util-linux;
  # without it the daemon never starts and the test times out at 3 s.
  nativeCheckInputs = [ util-linux ];

  # Upstream's release job sets this so `tutabridge --version` prints the
  # release; without it the binary reports the crate version plus "-dev"
  # (crates/bridge/src/lib.rs, VERSION).
  env.TUTABRIDGE_VERSION = version;

  # Build only the headless CLI. The workspace also contains the Tauri GUI
  # (src-tauri), which needs webkitgtk and a frontend bundle.
  cargoBuildFlags = [ "--package" "tutabridge" ];
  cargoTestFlags = [ "--package" "tutabridge" "--package" "tutabridge-core" ];

  meta = {
    description = "Local IMAP/SMTP bridge for Tuta encrypted email (headless CLI)";
    homepage = "https://github.com/spartanz51/tutabridge";
    license = lib.licenses.gpl3Plus;
    mainProgram = "tutabridge";
    platforms = lib.platforms.linux;
  };
}
