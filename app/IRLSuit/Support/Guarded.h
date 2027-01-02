#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// AVFoundation avisa de algunos errores con excepciones de Objective-C, que Swift no puede atrapar y cierran la app.
@interface Guarded : NSObject
/// Ejecuta el bloque. Devuelve el motivo si lanzó una excepción.
+ (nullable NSString *)run:(NS_NOESCAPE void (^)(void))block;
@end

NS_ASSUME_NONNULL_END
