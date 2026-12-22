import requests


def f(url):
    return requests.get(url, verify=False, timeout=5)
