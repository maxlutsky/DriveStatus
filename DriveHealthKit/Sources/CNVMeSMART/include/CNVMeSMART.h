//
//  CNVMeSMART.h
//  DriveHealthKit
//
//  Created by Max Lutsky.
//

#ifndef CNVMeSMART_h
#define CNVMeSMART_h

// `NVMeSMARTLibExternal.h` ships in the macOS SDK but is absent from the IOKit
// module map, so Swift cannot see `IONVMeSMARTInterface` or `NVMeSMARTData`
// without this shim.
#include <IOKit/storage/nvme/NVMeSMARTLibExternal.h>
#include <IOKit/IOCFPlugIn.h>

// The plug-in identifiers are defined as function-like macros, which Swift
// cannot use. Wrapping them lets Swift read the values straight from the SDK
// rather than restating the byte sequences.
//
// The `Get` prefix and the not-retained attribute together tell Swift these
// follow the CoreFoundation get rule, so it imports them as plain `CFUUID`
// instead of `Unmanaged<CFUUID>?` and callers need no memory management.

CF_ASSUME_NONNULL_BEGIN

static inline CFUUIDRef CNVMeSMARTGetUserClientTypeID(void) CF_RETURNS_NOT_RETAINED {
    return kIONVMeSMARTUserClientTypeID;
}

static inline CFUUIDRef CNVMeSMARTGetInterfaceID(void) CF_RETURNS_NOT_RETAINED {
    return kIONVMeSMARTInterfaceID;
}

static inline CFUUIDRef CNVMeSMARTGetCFPlugInInterfaceID(void) CF_RETURNS_NOT_RETAINED {
    return kIOCFPlugInInterfaceID;
}

CF_ASSUME_NONNULL_END

#endif /* CNVMeSMART_h */
