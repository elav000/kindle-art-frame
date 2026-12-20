# Kindle Paperwhite Art Frame

Convert a photo into a 16-shade grayscale PNG sized for a Kindle Paperwhite 4. Conversion runs locally on your Mac. You can also upload the finished image or send other files to a Kindle that already accepts SSH connections.

## Convert a photo

Install ImageMagick with `brew install imagemagick`, then run these commands from the repository directory:

```sh
./kindle.sh art photo.jpg
./kindle.sh art photo.jpg landscape
```

The script rotates the photo according to its orientation metadata, scales it to fill the screen, and crops from the center. It saves the result next to the original without modifying it.

| Orientation | Output | Size (pixels) |
| --- | --- | --- |
| Portrait (default) | `photo-kindle-portrait.png` | 1072 × 1448 |
| Landscape | `photo-kindle-landscape.png` | 1448 × 1072 |

Running the same conversion again replaces the generated PNG. For conversion alone, you can also run `./kindle-art.sh photo.jpg portrait`.

## Upload files

Uploads use OpenSSH's `scp`. Replace `192.0.2.10` with your Kindle's hostname or IP address. The destination directory must already exist.

```sh
# Save the PNG locally and upload a copy.
./kindle.sh art photo.jpg --to 192.0.2.10 --dir /mnt/us/artwork

# Copy files without converting them. This doesn't require ImageMagick.
./kindle.sh send 192.0.2.10 book.epub photo.png
```

Uploads default to user `root`, port `2222`, and directory `/mnt/us/`. Use key-based authentication on a trusted network. Use `--port` to change the port or `--legacy-scp` if the server doesn't support SFTP. Run `./kindle.sh --help` for all options.

## Tests

Run `bash tests/test-kindle.sh`. The tests convert a sample image with ImageMagick and record upload arguments locally without contacting a Kindle.
