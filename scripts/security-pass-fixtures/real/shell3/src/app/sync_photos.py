import subprocess


def run_it(cmd):
    return subprocess.run(
        cmd,
        shell=True)
