#!/usr/bin/env python3
"""
Skrip pelatihan model klasifikasi penyakit & hama singkong (SiKong) menggunakan
Transfer Learning (MobileNetV2 atau EfficientNetB0/Lite) + augmentasi data,
lalu mengekspor model `.tflite` (float16/int8) dan file `labels.txt`.

Contoh penggunaan:
  python tools/train_tflite.py --data_dir ./dataset_singkong --arch mobilenetv2 --epochs 20 --output_dir ./build_model
"""

import argparse
import json
from pathlib import Path

import tensorflow as tf


def build_model(num_classes: int, img_size: int, arch: str) -> tf.keras.Model:
    inputs = tf.keras.Input(shape=(img_size, img_size, 3))

    # Augmentasi data untuk kondisi pencahayaan & sudut kebun nyata
    x = tf.keras.Sequential(
        [
            tf.keras.layers.RandomFlip("horizontal_and_vertical"),
            tf.keras.layers.RandomRotation(0.2),
            tf.keras.layers.RandomZoom(0.15),
            tf.keras.layers.RandomContrast(0.2),
            tf.keras.layers.RandomBrightness(0.15),
        ],
        name="data_augmentation",
    )(inputs)

    if arch == "efficientnet":
        x = tf.keras.applications.efficientnet.preprocess_input(x)
        base = tf.keras.applications.EfficientNetB0(
            input_shape=(img_size, img_size, 3),
            include_top=False,
            weights="imagenet",
        )
    else:
        x = tf.keras.applications.mobilenet_v2.preprocess_input(x)
        base = tf.keras.applications.MobileNetV2(
            input_shape=(img_size, img_size, 3),
            include_top=False,
            weights="imagenet",
        )

    base.trainable = False
    x = base(x, training=False)
    x = tf.keras.layers.GlobalAveragePooling2D()(x)
    x = tf.keras.layers.Dropout(0.25)(x)
    outputs = tf.keras.layers.Dense(num_classes, activation="softmax")(x)

    model = tf.keras.Model(inputs, outputs)
    model.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=1e-3),
        loss="sparse_categorical_crossentropy",
        metrics=["accuracy"],
    )
    return model


def export_tflite(model: tf.keras.Model, output_path: Path, quantize: bool) -> None:
    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    if quantize:
        converter.optimizations = [tf.lite.Optimize.DEFAULT]
        converter.target_spec.supported_types = [tf.float16]
    tflite_bytes = converter.convert()
    output_path.write_bytes(tflite_bytes)
    print(f"[OK] Model TFLite tersimpan: {output_path} ({len(tflite_bytes) / 1024:.1f} KB)")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Latih model TFLite deteksi hama/penyakit singkong SiKong."
    )
    parser.add_argument(
        "--data_dir",
        required=True,
        help="Folder dataset dengan subfolder per kelas (mis. sehat/, tungau_merah/, kutu_putih/).",
    )
    parser.add_argument(
        "--arch",
        choices=["mobilenetv2", "efficientnet"],
        default="mobilenetv2",
        help="Arsitektur backbone transfer learning.",
    )
    parser.add_argument("--img_size", type=int, default=224, help="Ukuran gambar input.")
    parser.add_argument("--batch_size", type=int, default=16, help="Ukuran batch.")
    parser.add_argument("--epochs", type=int, default=20, help="Jumlah epoch tahap awal.")
    parser.add_argument(
        "--fine_tune_epochs",
        type=int,
        default=8,
        help="Jumlah epoch fine-tuning layer atas.",
    )
    parser.add_argument(
        "--output_dir",
        default="./build_model",
        help="Folder hasil ekspor model .tflite dan labels.txt.",
    )
    parser.add_argument(
        "--no_quantize",
        action="store_true",
        help="Nonaktifkan kuantisasi float16.",
    )
    args = parser.parse_args()

    data_dir = Path(args.data_dir)
    if not data_dir.exists():
        raise SystemExit(f"Folder dataset tidak ditemukan: {data_dir}")

    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)

    train_ds = tf.keras.utils.image_dataset_from_directory(
        data_dir,
        validation_split=0.2,
        subset="training",
        seed=42,
        image_size=(args.img_size, args.img_size),
        batch_size=args.batch_size,
    )
    val_ds = tf.keras.utils.image_dataset_from_directory(
        data_dir,
        validation_split=0.2,
        subset="validation",
        seed=42,
        image_size=(args.img_size, args.img_size),
        batch_size=args.batch_size,
    )

    class_names = train_ds.class_names
    print(f"[INFO] Kelas ditemukan ({len(class_names)}): {class_names}")

    autotune = tf.data.AUTOTUNE
    train_ds = train_ds.shuffle(256).prefetch(buffer_size=autotune)
    val_ds = val_ds.prefetch(buffer_size=autotune)

    model = build_model(len(class_names), args.img_size, args.arch)
    callbacks = [
        tf.keras.callbacks.EarlyStopping(
            monitor="val_loss", patience=4, restore_best_weights=True
        ),
    ]

    print("[INFO] Tahap 1: Transfer Learning (backbone dibekukan)...")
    model.fit(train_ds, validation_data=val_ds, epochs=args.epochs, callbacks=callbacks)

    if args.fine_tune_epochs > 0:
        print("[INFO] Tahap 2: Fine-tuning sebagian layer atas...")
        base_layer = model.layers[2]
        base_layer.trainable = True
        for layer in base_layer.layers[:-30]:
            layer.trainable = False
        model.compile(
            optimizer=tf.keras.optimizers.Adam(learning_rate=1e-4),
            loss="sparse_categorical_crossentropy",
            metrics=["accuracy"],
        )
        model.fit(
            train_ds,
            validation_data=val_ds,
            epochs=args.fine_tune_epochs,
            callbacks=callbacks,
        )

    val_loss, val_acc = model.evaluate(val_ds)
    print(f"[HASIL] Akurasi validasi akhir: {val_acc * 100:.2f}% (loss={val_loss:.4f})")

    labels_path = output_dir / "labels.txt"
    labels_path.write_text("\n".join(class_names) + "\n", encoding="utf-8")
    print(f"[OK] File label tersimpan: {labels_path}")

    tflite_path = output_dir / "sikong_pest_model.tflite"
    export_tflite(model, tflite_path, quantize=not args.no_quantize)

    meta = {
        "architecture": args.arch,
        "img_size": args.img_size,
        "classes": class_names,
        "val_accuracy": round(float(val_acc), 4),
        "val_loss": round(float(val_loss), 4),
    }
    (output_dir / "model_metadata.json").write_text(
        json.dumps(meta, indent=2), encoding="utf-8"
    )
    print("[SELESAI] Model & labels.txt siap diintegrasikan ke SiKong.")


if __name__ == "__main__":
    main()
