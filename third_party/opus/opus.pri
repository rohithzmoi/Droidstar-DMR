# ---------------------------------------------------------------------------
# Opus 1.5.2 (https://opus-codec.org, BSD 3-clause licence, see COPYING)
# Vendored as a pure C-float build without SIMD/intrinsics/assembler, so that it
# builds with the Android NDK Clang for all ABIs (arm64-v8a, armeabi-v7a, x86,
# x86_64) without configure/CMake.
#
# Integration into the main project:   android { include(third_party/opus/opus.pri) }
#
# - C++ code (e.g. fmf.h) uses #include <opus/opus.h> -> $$PWD/include
# - The internal Opus include paths (celt, silk, silk/float) and defines
# are passed ONLY to the C compiler (QMAKE_CFLAGS) so that Opus headers
# such as kiss_fft.h or debug.h do not mask project headers of the same name in C++
# files.
# - celt/kiss_fft.c is included via opus_celt_kiss_fft.c because
# qmake places all object files in a single folder and codec2/kiss_fft.cpp
# would otherwise also generate kiss_fft.o.
# ---------------------------------------------------------------------------

INCLUDEPATH += $$PWD/include

OPUS_CFLAGS = \
    -I$$shell_quote($$PWD/include/opus) \
    -I$$shell_quote($$PWD/celt) \
    -I$$shell_quote($$PWD/silk) \
    -I$$shell_quote($$PWD/silk/float) \
    -DOPUS_BUILD -DVAR_ARRAYS -DHAVE_LRINT -DHAVE_LRINTF
QMAKE_CFLAGS += $$OPUS_CFLAGS

HEADERS += \
    $$PWD/include/opus/opus.h \
    $$PWD/include/opus/opus_defines.h \
    $$PWD/include/opus/opus_types.h \
    $$PWD/include/opus/opus_multistream.h \
    $$PWD/include/opus/opus_projection.h

SOURCES += \
    $$PWD/celt/bands.c \
    $$PWD/celt/celt.c \
    $$PWD/celt/celt_encoder.c \
    $$PWD/celt/celt_decoder.c \
    $$PWD/celt/cwrs.c \
    $$PWD/celt/entcode.c \
    $$PWD/celt/entdec.c \
    $$PWD/celt/entenc.c \
    $$PWD/celt/laplace.c \
    $$PWD/celt/mathops.c \
    $$PWD/celt/mdct.c \
    $$PWD/celt/modes.c \
    $$PWD/celt/pitch.c \
    $$PWD/celt/celt_lpc.c \
    $$PWD/celt/quant_bands.c \
    $$PWD/celt/rate.c \
    $$PWD/celt/vq.c \
    $$PWD/silk/CNG.c \
    $$PWD/silk/code_signs.c \
    $$PWD/silk/init_decoder.c \
    $$PWD/silk/decode_core.c \
    $$PWD/silk/decode_frame.c \
    $$PWD/silk/decode_parameters.c \
    $$PWD/silk/decode_indices.c \
    $$PWD/silk/decode_pulses.c \
    $$PWD/silk/decoder_set_fs.c \
    $$PWD/silk/dec_API.c \
    $$PWD/silk/enc_API.c \
    $$PWD/silk/encode_indices.c \
    $$PWD/silk/encode_pulses.c \
    $$PWD/silk/gain_quant.c \
    $$PWD/silk/interpolate.c \
    $$PWD/silk/LP_variable_cutoff.c \
    $$PWD/silk/NLSF_decode.c \
    $$PWD/silk/NSQ.c \
    $$PWD/silk/NSQ_del_dec.c \
    $$PWD/silk/PLC.c \
    $$PWD/silk/shell_coder.c \
    $$PWD/silk/tables_gain.c \
    $$PWD/silk/tables_LTP.c \
    $$PWD/silk/tables_NLSF_CB_NB_MB.c \
    $$PWD/silk/tables_NLSF_CB_WB.c \
    $$PWD/silk/tables_other.c \
    $$PWD/silk/tables_pitch_lag.c \
    $$PWD/silk/tables_pulses_per_block.c \
    $$PWD/silk/VAD.c \
    $$PWD/silk/control_audio_bandwidth.c \
    $$PWD/silk/quant_LTP_gains.c \
    $$PWD/silk/VQ_WMat_EC.c \
    $$PWD/silk/HP_variable_cutoff.c \
    $$PWD/silk/NLSF_encode.c \
    $$PWD/silk/NLSF_VQ.c \
    $$PWD/silk/NLSF_unpack.c \
    $$PWD/silk/NLSF_del_dec_quant.c \
    $$PWD/silk/process_NLSFs.c \
    $$PWD/silk/stereo_LR_to_MS.c \
    $$PWD/silk/stereo_MS_to_LR.c \
    $$PWD/silk/check_control_input.c \
    $$PWD/silk/control_SNR.c \
    $$PWD/silk/init_encoder.c \
    $$PWD/silk/control_codec.c \
    $$PWD/silk/A2NLSF.c \
    $$PWD/silk/ana_filt_bank_1.c \
    $$PWD/silk/biquad_alt.c \
    $$PWD/silk/bwexpander_32.c \
    $$PWD/silk/bwexpander.c \
    $$PWD/silk/debug.c \
    $$PWD/silk/decode_pitch.c \
    $$PWD/silk/inner_prod_aligned.c \
    $$PWD/silk/lin2log.c \
    $$PWD/silk/log2lin.c \
    $$PWD/silk/LPC_analysis_filter.c \
    $$PWD/silk/LPC_inv_pred_gain.c \
    $$PWD/silk/table_LSF_cos.c \
    $$PWD/silk/NLSF2A.c \
    $$PWD/silk/NLSF_stabilize.c \
    $$PWD/silk/NLSF_VQ_weights_laroia.c \
    $$PWD/silk/pitch_est_tables.c \
    $$PWD/silk/resampler.c \
    $$PWD/silk/resampler_down2_3.c \
    $$PWD/silk/resampler_down2.c \
    $$PWD/silk/resampler_private_AR2.c \
    $$PWD/silk/resampler_private_down_FIR.c \
    $$PWD/silk/resampler_private_IIR_FIR.c \
    $$PWD/silk/resampler_private_up2_HQ.c \
    $$PWD/silk/resampler_rom.c \
    $$PWD/silk/sigm_Q15.c \
    $$PWD/silk/sort.c \
    $$PWD/silk/sum_sqr_shift.c \
    $$PWD/silk/stereo_decode_pred.c \
    $$PWD/silk/stereo_encode_pred.c \
    $$PWD/silk/stereo_find_predictor.c \
    $$PWD/silk/stereo_quant_pred.c \
    $$PWD/silk/LPC_fit.c \
    $$PWD/silk/float/apply_sine_window_FLP.c \
    $$PWD/silk/float/corrMatrix_FLP.c \
    $$PWD/silk/float/encode_frame_FLP.c \
    $$PWD/silk/float/find_LPC_FLP.c \
    $$PWD/silk/float/find_LTP_FLP.c \
    $$PWD/silk/float/find_pitch_lags_FLP.c \
    $$PWD/silk/float/find_pred_coefs_FLP.c \
    $$PWD/silk/float/LPC_analysis_filter_FLP.c \
    $$PWD/silk/float/LTP_analysis_filter_FLP.c \
    $$PWD/silk/float/LTP_scale_ctrl_FLP.c \
    $$PWD/silk/float/noise_shape_analysis_FLP.c \
    $$PWD/silk/float/process_gains_FLP.c \
    $$PWD/silk/float/regularize_correlations_FLP.c \
    $$PWD/silk/float/residual_energy_FLP.c \
    $$PWD/silk/float/warped_autocorrelation_FLP.c \
    $$PWD/silk/float/wrappers_FLP.c \
    $$PWD/silk/float/autocorrelation_FLP.c \
    $$PWD/silk/float/burg_modified_FLP.c \
    $$PWD/silk/float/bwexpander_FLP.c \
    $$PWD/silk/float/energy_FLP.c \
    $$PWD/silk/float/inner_product_FLP.c \
    $$PWD/silk/float/k2a_FLP.c \
    $$PWD/silk/float/LPC_inv_pred_gain_FLP.c \
    $$PWD/silk/float/pitch_analysis_core_FLP.c \
    $$PWD/silk/float/scale_copy_vector_FLP.c \
    $$PWD/silk/float/scale_vector_FLP.c \
    $$PWD/silk/float/schur_FLP.c \
    $$PWD/silk/float/sort_FLP.c \
    $$PWD/src/opus.c \
    $$PWD/src/opus_decoder.c \
    $$PWD/src/opus_encoder.c \
    $$PWD/src/extensions.c \
    $$PWD/src/opus_multistream.c \
    $$PWD/src/opus_multistream_encoder.c \
    $$PWD/src/opus_multistream_decoder.c \
    $$PWD/src/repacketizer.c \
    $$PWD/src/opus_projection_encoder.c \
    $$PWD/src/opus_projection_decoder.c \
    $$PWD/src/mapping_matrix.c \
    $$PWD/src/analysis.c \
    $$PWD/src/mlp.c \
    $$PWD/src/mlp_data.c \
    $$PWD/opus_celt_kiss_fft.c
