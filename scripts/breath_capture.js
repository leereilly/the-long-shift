/* Live analysis only. No recorder, persistent samples, or network upload. */
(function (root) {
    "use strict";
    function features(samples, sampleRate) {
        const stride = Math.max(1, Math.ceil(sampleRate / 12000));
        const data = [];
        let mean = 0;
        for (let i = 0; i < samples.length; i += stride) {
            data.push(samples[i]);
            mean += samples[i];
        }
        mean /= data.length;
        let energy = 0, lowEnergy = 0, low = 0, tonality = 0;
        const rate = sampleRate / stride, alpha = 1 - Math.exp(-2 * Math.PI * 600 / rate);
        for (let i = 0; i < data.length; i++) {
            data[i] -= mean;
            energy += data[i] * data[i];
            low += alpha * (data[i] - low);
            lowEnergy += low * low;
        }
        for (let lag = Math.max(1, Math.floor(rate / 400)); lag < Math.min(data.length / 2, Math.ceil(rate / 80)); lag += 4) {
            let correlation = 0, a = 0, b = 0;
            for (let i = 0; i < data.length - lag; i++) {
                correlation += data[i] * data[i + lag];
                a += data[i] * data[i];
                b += data[i + lag] * data[i + lag];
            }
            tonality = Math.max(tonality, correlation / Math.max(1e-9, Math.sqrt(a * b)));
        }
        return {rms: Math.sqrt(energy / data.length), tonality, low_ratio: lowEnergy / Math.max(1e-9, energy)};
    }
    function createCapture(environment = root) {
        let generation = 0, stream = null, context = null, source = null, analyser = null;
        let status = "idle", error = "";
        function stop() {
            generation++;
            source?.disconnect();
            analyser?.disconnect();
            stream?.getTracks().forEach(track => track.stop());
            if (context) void context.close().catch(() => {});
            stream = context = source = analyser = null;
            status = "idle";
        }
        async function start() {
            if (status !== "idle") return;
            if (!environment.isSecureContext || !environment.navigator?.mediaDevices?.getUserMedia) {
                status = "error";
                error = "Microphone needs HTTPS and browser permission. Try opening the game directly.";
                return;
            }
            const token = ++generation;
            status = "requesting";
            let pendingContext = null, pendingStream = null;
            try {
                const Context = environment.AudioContext || environment.webkitAudioContext;
                pendingContext = new Context();
                context = pendingContext;
                const resumed = pendingContext.resume().then(() => null, failure => failure);
                pendingStream = await environment.navigator.mediaDevices.getUserMedia({
                    audio: {echoCancellation: true, noiseSuppression: false, autoGainControl: false}, video: false
                });
                if (token !== generation || environment.document?.hidden) {
                    pendingStream.getTracks().forEach(track => track.stop());
                    await pendingContext.close().catch(() => {});
                    if (token === generation) {
                        stop();
                        status = "error";
                        error = "Microphone request cancelled when the page was hidden.";
                    }
                    return;
                }
                stream = pendingStream;
                const resumeFailure = await resumed;
                if (resumeFailure) throw resumeFailure;
                if (token !== generation) return;
                if (context.state !== "running") throw new Error("Click Enable Microphone to activate browser audio.");
                source = context.createMediaStreamSource(stream);
                analyser = context.createAnalyser();
                analyser.fftSize = 2048;
                source.connect(analyser);
                status = "live";
            } catch (failure) {
                pendingStream?.getTracks().forEach(track => track.stop());
                if (token !== generation) return;
                stop();
                status = "error";
                error = failure.name === "NotAllowedError"
                    ? "Microphone denied or blocked by the page's iframe policy."
                    : failure.name === "NotFoundError" ? "No microphone found."
                    : "Microphone unavailable. " + failure.message;
            }
        }
        function read() {
            if (status !== "live") return {status, error};
            if (environment.document?.hidden || context.state !== "running" ||
                stream.getAudioTracks().some(track => track.readyState !== "live" || track.muted)) {
                stop();
                return {status: "error", error: "Microphone became unavailable."};
            }
            const samples = new Float32Array(analyser.fftSize);
            analyser.getFloatTimeDomainData(samples);
            return {status, ...features(samples, context.sampleRate)};
        }
        return {start, stop, read};
    }
    if (typeof module !== "undefined") module.exports = {features, createCapture};
    else root.shiftHappensBreath = createCapture(root);
})(typeof window === "undefined" ? globalThis : window);
