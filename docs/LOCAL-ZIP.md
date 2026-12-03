# Local zip

Build notes moved from the README.

`make zip` writes `zips/ada-iterative-topology-v0.7.1.zip`, which unpacks to
`ada-iterative-topology-v0.7.1/`. Then, one command per step:

```
cd ada-iterative-topology-v0.7.1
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

```
./bin/it riemann >> results.txt
```

```
./bin/it hopf >> results.txt
```

Upload `results.txt`.
