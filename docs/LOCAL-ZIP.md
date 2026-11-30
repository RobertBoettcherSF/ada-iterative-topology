# Local zip

Build notes moved from the README.

`make zip` writes `zips/ada-iterative-topology-v0.5.1.zip`, which unpacks to
`ada-iterative-topology-v0.5.1/`. Then, one command per step:

```
cd ada-iterative-topology-v0.5.1
```

```
make test > results.txt 2>&1
```

```
./bin/it pi >> results.txt
```

```
./bin/it epicycles >> results.txt
```

```
./bin/it lissajous >> results.txt
```

```
./bin/it collatz >> results.txt
```

```
./bin/it mandelbrot >> results.txt
```

Upload `results.txt`.
