import os
import posixpath
import shutil
import sys
import tarfile

TERRAFORM_SUFFIXES = (".tf", ".tf.json", ".tfvars", ".tfvars.json")


def fail(message):
    print(f"::error::{message}")
    sys.exit(1)


def clean(path):
    path = path.strip()
    if not path or path.startswith("/") or "\\" in path or ".." in path.split("/"):
        return None
    return posixpath.normpath(path)


def within(path, root):
    return path == root or path.startswith(root + "/")


def forbidden(path):
    parts = path.split("/")
    return (
        any(part in (".git", ".github") or part.startswith(".terraform") for part in parts)
        or parts[-1].endswith(TERRAFORM_SUFFIXES)
    )


working_directory = clean(os.environ["WORKING_DIRECTORY"])
if working_directory is None:
    fail("working-directory must be a path inside the repository.")

outputs = []
for line in os.environ["BUILD_OUTPUT"].splitlines():
    if not line.strip():
        continue
    path = clean(line)
    if path is None or path == ".":
        fail(f"build-output {line.strip()!r} must be a path inside the repository.")
    if within(working_directory, path):
        fail(f"build-output {path!r} contains the Terraform directory {working_directory!r}.")
    if forbidden(path):
        fail(f"build-output {path!r} is a Git, GitHub or Terraform path.")
    outputs.append(path)

with tarfile.open(os.environ["ARCHIVE"]) as archive:
    members = archive.getmembers()
    for member in members:
        path = clean(member.name)
        if not (member.isfile() or member.isdir()):
            fail(f"{member.name!r} in the build output is not a regular file or directory.")
        if path is None or forbidden(path) or not any(within(path, o) for o in outputs):
            fail(f"{member.name!r} in the build output is outside build-output or is a Terraform file.")

    for path in outputs:
        if os.path.islink(path) or os.path.isfile(path):
            os.remove(path)
        elif os.path.isdir(path):
            shutil.rmtree(path)

    archive.extractall(path=".", members=members, filter="data")

files = sum(1 for member in members if member.isfile())
print(f"Restored {files} files into {', '.join(outputs)}")
