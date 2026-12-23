Extension { #name : 'FileReference' }

{ #category : '*Distributed' }
FileReference >> distributedLocation [
	"What a worker needs to find the file: its name, or myself when I belong to another file system than that of the machine. Both understand #asFileReference."

	^ filesystem isDiskFileSystem
		  ifTrue: [ self fullName ]
		  ifFalse: [ self asAbsolute ]
]
