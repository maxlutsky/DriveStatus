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

#endif /* CNVMeSMART_h */
