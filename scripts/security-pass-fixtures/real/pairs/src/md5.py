import hashlib


def f(data):
    return hashlib.md5(data).hexdigest()
