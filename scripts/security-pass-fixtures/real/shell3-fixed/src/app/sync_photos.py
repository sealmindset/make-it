import shlex
import subprocess


def run_it(cmd):
    return subprocess.run(shlex.split(cmd), check=True)
