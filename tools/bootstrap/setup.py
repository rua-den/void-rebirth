"""Install the approved GUT pin and optionally the approved Godot binary."""

import argparse
import json
import sys

from dependencies import install_engine, install_gut, verify_gut


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", action="store_true", help="Also download the pinned engine")
    parser.add_argument("--gut-archive", help="Use an existing archive; its checksum must match")
    parser.add_argument("--engine-archive", help="Use an existing engine archive with --engine")
    args = parser.parse_args()
    if args.engine_archive and not args.engine:
        parser.error("--engine-archive requires --engine")
    try:
        install_gut(args.gut_archive)
        result = {"gut": verify_gut()}
        if args.engine:
            result["engine"] = str(install_engine(args.engine_archive))
        print(json.dumps(result, indent=2))
        return 0
    except (OSError, ValueError) as error:
        print(f"Bootstrap setup failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
