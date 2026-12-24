Extension { #name : 'DsWindowsLibrary' }

{ #category : '*Distributed-Tests' }
DsWindowsLibrary >> securityOf: path parts: parts into: descriptor size: size needed: needed [

	^ self
		  ffiCall: #( int GetFileSecurityW #( void #* path #, uint32 parts #, void #* descriptor #, uint32 size #, void #* needed ) )
		  library: 'advapi32.dll'
]

{ #category : '*Distributed-Tests' }
DsWindowsLibrary >> suspend: process [

	^ self ffiCall: #( uint32 NtSuspendProcess #( void #* process ) ) library: 'ntdll.dll'
]
