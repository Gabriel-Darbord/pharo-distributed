Extension { #name : 'DsWindowsSystem' }

{ #category : '*Distributed-Tests' }
DsWindowsSystem >> isPrivate: aFileReference [
	"Whether the only rule of the directory is that its owner may do all. The numbers are places in a descriptor of Windows: 16r1000 says that rules from above do not count."

	| rules descriptor list |
	rules := 4.
	descriptor := ByteArray new: 1024.
	(self library
		 securityOf: (self wide: (self pathOf: aFileReference))
		 parts: rules
		 into: descriptor
		 size: descriptor size
		 needed: (ByteArray new: 4)) = 0 ifTrue: [ self signalLastError: 'Cannot read who may use a directory' ].
	list := descriptor unsignedLongAt: 17.
	^ ((descriptor unsignedShortAt: 3) allMask: 16r1000) and: [
			  (descriptor unsignedShortAt: list + 5) = 1 and: [
					  ExternalAddress allocate: 128 bytesDuring: [ :user |
							  user
								  replaceFrom: 1
								  to: 68
								  with: descriptor
								  startingAt: list + 17.
							  (self textOfUser: user) = self user ] ] ]
]

{ #category : '*Distributed-Tests' }
DsWindowsSystem >> suspend: pid [
	"Stop the process where it is. It keeps its connections and says nothing."

	| suspend |
	suspend := 16r800.
	self
		withProcess: pid
		access: suspend
		do: [ :process | self library suspend: process ]
		ifNone: [ self signalLastError: 'Cannot suspend a process' ]
]
