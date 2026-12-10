#if !hasFeature(Embedded)
    extension Swift.RawRepresentable {
        func written(by writer: Fingerprint.Writer) -> Bool {
            writer.write(self.rawValue)
        }
    }
#endif
