#!/bin/zsh
# Fetches the model weights the tracker uses into work/models/ (each in its own folder). All ungated; no account or licence click.
#   get_models.sh            what the pipeline needs (about 1.4 GB unpacked)
#   get_models.sh masks      also SAM2.1 large for sam.py (0.86 GB; quick.py does without)
#   get_models.sh extra      also the models that were tried and not kept (ViTPose++-H, YOLOX, MediaPipe, MoGe-2, SAM2.1 base+)
M=${0:A:h}/../../work/models
H=https://huggingface.co
get() { mkdir -p ${2:h}; [ -s "$2" ] || { curl -sS -L --fail --retry 3 -o "$2.part" "$1" && mv "$2.part" "$2"; }; ls -la "$2"; }
unz() { [ -d "$2" ] || { mkdir -p "$2" && unzip -q "$1" -d "$2" && rm "$1"; }; }
# 2D key points (Apache-2.0)
get https://download.openmmlab.com/mmpose/v1/projects/rtmw/onnx_sdk/rtmw-dw-x-l_simcc-cocktail14_270e-384x288_20231122.zip $M/rtmw_xl/rtmw.zip && unz $M/rtmw_xl/rtmw.zip $M/rtmw_xl/x
get https://download.openmmlab.com/mmpose/v1/projects/rtmposev1/onnx_sdk/rtmpose-x_simcc-body7_pt-body7-halpe26_700e-384x288-7fb6e239_20230606.zip $M/rtmpose_h26/rtmpose.zip && unz $M/rtmpose_h26/rtmpose.zip $M/rtmpose_h26/x
get $H/Soykaf/RTMW3D-x/resolve/main/onnx/rtmw3d-x_8xb64_cocktail14-384x288-b0a0eab7_20240626.onnx $M/rtmw3d/rtmw3d-x.onnx
# 3D lifter (Apache-2.0)
for f in LICENSE README.md; do get $H/walterzhu/MotionBERT/resolve/main/$f $M/motionbert/$f; done
for f in MB_ft_h36m MB_ft_h36m_global MB_ft_h36m_global_lite; do get $H/walterzhu/MotionBERT/resolve/main/configs/pose3d/$f.yaml $M/motionbert/$f.yaml; done
get $H/walterzhu/MotionBERT/resolve/main/checkpoint/pose3d/FT_MB_lite_MB_ft_h36m_global_lite/best_epoch.bin $M/motionbert/global_lite.bin
get $H/walterzhu/MotionBERT/resolve/main/checkpoint/pose3d/FT_MB_release_MB_ft_h36m/best_epoch.bin $M/motionbert/ft_h36m.bin
# boxes, and masks if asked for (Apache-2.0)
[ -z "$1" ] || for f in config.json preprocessor_config.json processor_config.json video_preprocessor_config.json model.safetensors README.md; do get $H/facebook/sam2.1-hiera-large/resolve/main/$f $M/sam2/$f; done
for f in config.json preprocessor_config.json model.safetensors README.md; do get $H/PekingU/rtdetr_v2_r101vd/resolve/main/$f $M/rtdetr/$f; done
# camera tilt and focal length (code Apache-2.0, weights CC BY 4.0)
for f in pinhole distorted; do get https://github.com/cvg/GeoCalib/releases/download/v1.0/geocalib-$f.tar $M/geocalib/geocalib-$f.tar; done
[ "$1" = extra ] || exit 0
for f in config.json preprocessor_config.json model.safetensors README.md; do get $H/usyd-community/vitpose-plus-huge/resolve/main/$f $M/vitpose_h/$f; done
get https://download.openmmlab.com/mmpose/v1/projects/rtmposev1/onnx_sdk/yolox_x_8xb8-300e_humanart-a39d44ed.zip $M/yolox/yolox_x.zip && unz $M/yolox/yolox_x.zip $M/yolox/x
get https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_heavy/float16/latest/pose_landmarker_heavy.task $M/mediapipe/pose_landmarker_heavy.task
get $H/Ruicheng/moge-2-vitl-normal/resolve/main/model.pt $M/moge2/model.pt
for f in config.json preprocessor_config.json processor_config.json video_preprocessor_config.json model.safetensors README.md; do get $H/facebook/sam2.1-hiera-base-plus/resolve/main/$f $M/sam2_bp/$f; done
