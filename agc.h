#ifndef AGC_H
#define AGC_H

// AGC nach dem Vorbild de.dj1jay.jaytrxpoc.audio.Agc (Agc.kt), 1:1 nach C++ portiert.
// Wirkt auf 16-bit-Mono-PCM beliebiger Abtastrate (RMS-basiert, pro Frame).

#include <QByteArray>
#include <QtGlobal>
#include <algorithm>
#include <cmath>

class Agc
{
public:
    Agc() = default;

    void setEnabled(bool on) { m_enabled = on; }
    bool enabled() const { return m_enabled; }

    // Neuer Gegner: Anstieg neu primen (wie Agc.onTalkerStart)
    void onTalkerStart() { m_env = 0.0f; m_primed = false; }

    // Neutralstellung, z. B. nach TX-Ende (Halbduplex)
    void reset()
    {
        m_gain = 1.0f;
        m_prevGain = 1.0f;
        m_env = 0.0f;
        m_primed = false;
    }

    void process(int16_t *pcm, int count)
    {
        if (!m_enabled || pcm == nullptr || count <= 0)
            return;

        // 1) RMS des Frames
        double sum = 0.0;
        for (int i = 0; i < count; ++i) {
            const double s = pcm[i];
            sum += s * s;
        }
        const float rms = static_cast<float>(std::sqrt(sum / count));

        // 2) Nur oberhalb der Rauschschwelle regeln
        if (rms >= std::max(m_noiseFloor, m_env * 0.22f)) {
            if (!m_primed) {
                // erster aktiver Frame: env setzen, Gain sofort scharf stellen
                m_env = rms;
                m_gain = coerce(m_targetRms / rms, m_minGain, m_maxGain);
                m_primed = true;
            } else {
                // env folgt schnell steigend, langsam fallend
                m_env += (rms - m_env) * (rms > m_env ? 0.5f : 0.05f);
                if (m_env > 1.0f) {
                    const float target = coerce(m_targetRms / m_env, m_minGain, m_maxGain);
                    const float ratio = target / m_gain;
                    // nur außerhalb der Bandbreite 0,93–1,1 nachregeln
                    if (ratio < m_loBand || ratio > m_hiBand) {
                        const float alpha = (target < m_gain) ? 0.6f : 0.06f;
                        m_gain += (target - m_gain) * alpha;
                        m_gain = coerce(m_gain, m_minGain, m_maxGain);
                    }
                }
            }
        }

        // 3) Anwenden: linearer Gain-Verlauf über den Frame (Klick-Schutz),
        //    darüber Tanh-Softlimit Knie 15000 / Deckel 30000
        const float g0 = m_prevGain;
        const float step = (m_gain - m_prevGain) / count;
        m_prevGain = m_gain;

        for (int i = 0; i < count; ++i) {
            float x = pcm[i] * (g0 + i * step);

            const bool neg = x < 0.0f;
            float a = neg ? -x : x;

            if (a > m_limKnee) {
                a = m_limKnee + (m_limCeil - m_limKnee)
                * static_cast<float>(std::tanh(
                    (a - m_limKnee) / (m_limCeil - m_limKnee)));
                x = neg ? -a : a;
            }
            pcm[i] = static_cast<int16_t>(
                std::clamp(x, -32768.0f, 32767.0f));
        }
    }

    // Für eure Konvention: Audio-Blöcke laufen als QByteArray über Threads
    void process(QByteArray &ba)
    {
        process(reinterpret_cast<int16_t *>(ba.data()),
                ba.size() / static_cast<int>(sizeof(int16_t)));
    }

    // RX-Fahrstuhl: Standard 6,0 (+15,6 dB); für das bekannte ~18-dB-Defizit
    // im FMF-RX z. B. 8,0 (+18,1 dB) setzen
    void setMaxGain(float g) { m_maxGain = g; }

private:
    static float coerce(float v, float lo, float hi)
    {
        return std::min(std::max(v, lo), hi);
    }

    bool m_enabled = false;
    float m_env = 0.0f;      // geglättete Frame-Energie (RMS)
    float m_gain = 1.0f;     // aktuelles Gain
    float m_prevGain = 1.0f; // Gain des Vorrahmens (für Interpolation)
    bool m_primed = false;

    // Konstanten aus dem Original
    float m_targetRms = 7000.0f;  // Zielpegel ≈ −13,4 dBFS
    float m_minGain = 0.3f;       // −10,5 dB
    float m_maxGain = 6.0f;       // +15,6 dB
    float m_noiseFloor = 380.0f;  // Gate-Schwelle (RMS)
    float m_loBand = 0.93f;       // Regel-Bandbreite
    float m_hiBand = 1.1f;
    float m_limKnee = 15000.0f;   // Softlimit ab hier
    float m_limCeil = 30000.0f;   // Tanh-Deckel
};

#endif // AGC_H